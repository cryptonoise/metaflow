import SwiftUI
import AppKit
import ImageIO
import AVFoundation
import UniformTypeIdentifiers

/// Загрузка миниатюр: память (NSCache) → кэш на диске → быстрая генерация (ImageIO / AVFoundation).
///
/// Почему прокрутка больше не тормозит:
///  • миниатюры считаются ImageIO с уменьшением прямо при декодировании JPEG и сразу «разворачиваются»
///    в фоновом потоке — на главном потоке остаётся только вывод готовой картинки;
///  • готовые миниатюры сохраняются на диск (~/Library/Caches/MetaFlow/thumbs), при следующем запуске
///    они читаются за миллисекунды;
///  • после открытия папки превью всех файлов заранее готовятся в фоне, и пропорции карточек известны
///    до того, как карточка появилась на экране (список не «прыгает»).
final class ThumbnailLoader: @unchecked Sendable {
    static let shared = ThumbnailLoader()
    private let cache = NSCache<NSString, NSImage>()
    private let diskDir: URL

    /// Превью для видимых карточек (приоритет) и фоновая подготовка (не мешает прокрутке)
    private let visibleQueue: OperationQueue = {
        let q = OperationQueue()
        q.name = "metaflow.thumbs.visible"
        q.maxConcurrentOperationCount = 4
        q.qualityOfService = .userInitiated
        return q
    }()
    private let backgroundQueue: OperationQueue = {
        let q = OperationQueue()
        q.name = "metaflow.thumbs.background"
        q.maxConcurrentOperationCount = 2
        q.qualityOfService = .utility
        return q
    }()

    private final class CancelFlag: @unchecked Sendable {
        private let lock = NSLock()
        private var value = false
        func set() { lock.lock(); value = true; lock.unlock() }
        var isSet: Bool { lock.lock(); defer { lock.unlock() }; return value }
    }

    private init() {
        cache.totalCostLimit = 256 * 1024 * 1024
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        diskDir = base.appendingPathComponent("MetaFlow/thumbs", isDirectory: true)
        try? FileManager.default.createDirectory(at: diskDir, withIntermediateDirectories: true)
        backgroundQueue.addOperation { [diskDir] in Self.pruneDisk(diskDir) }
    }

    // MARK: Память

    private func key(_ url: URL, _ w: Int) -> NSString { "\(url.path)|\(w)" as NSString }

    func cached(_ url: URL, width w: Int) -> NSImage? {
        cache.object(forKey: key(url, w))
    }

    private func store(_ image: NSImage, _ url: URL, _ w: Int) {
        let cost = Int(image.size.width * image.size.height) * 16   // @2x, 4 байта на пиксель
        cache.setObject(image, forKey: key(url, w), cost: cost)
    }

    // MARK: Размер

    /// Размер большей стороны в пикселях. Для карточек округляется вверх до шага 64, чтобы кэш на диске
    /// не пересоздавался при каждом движении ползунка.
    private func pixelSize(width w: Int, fitting: Bool) -> Int {
        if fitting { return Int((Double(w) * 1.4 * 2 / 64).rounded(.up)) * 64 }
        return max(64, w * 2)
    }

    // MARK: Загрузка

    /// `fitting`: превью для карточек — вписывается в квадрат побольше, чтобы вертикальные кадры были чёткими
    func load(_ url: URL, width w: Int, fitting: Bool = false) async -> NSImage? {
        if let c = cached(url, width: w) { return c }
        let px = pixelSize(width: w, fitting: fitting)
        let flag = CancelFlag()
        let image: NSImage? = await withTaskCancellationHandler {
            await withCheckedContinuation { (cont: CheckedContinuation<NSImage?, Never>) in
                visibleQueue.addOperation { [self] in
                    if flag.isSet { cont.resume(returning: nil); return }
                    cont.resume(returning: self.render(url, px: px))
                }
            }
        } onCancel: {
            flag.set()
        }
        if let image { store(image, url, w) }
        return image
    }

    /// Фоновая подгрузка в память (несколько ближайших карточек)
    func prefetch(_ urls: [URL], width w: Int) {
        let px = pixelSize(width: w, fitting: true)
        for u in urls where cached(u, width: w) == nil {
            backgroundQueue.addOperation { [self] in
                if cached(u, width: w) != nil { return }
                if let img = render(u, px: px) { store(img, u, w) }
            }
        }
    }

    /// Заранее готовит превью всех файлов папки на диске и запоминает пропорции карточек
    func precache(_ items: [MediaItem], width w: Int) {
        let px = pixelSize(width: w, fitting: true)
        for item in items {
            let url = item.url
            backgroundQueue.addOperation { [self] in
                let file = diskFile(url, px: px)
                var size: CGSize?
                if FileManager.default.fileExists(atPath: file.path) {
                    size = Self.pixelDimensions(of: file)
                } else if let cg = Self.generate(url, px: px) {
                    Self.writeJPEG(cg, to: file)
                    size = CGSize(width: cg.width, height: cg.height)
                }
                if let s = size, s.height > 0 {
                    let aspect = s.width / s.height
                    DispatchQueue.main.async { if item.aspect == nil { item.aspect = aspect } }
                }
            }
        }
    }

    /// Пропорции фото по заголовку файла (без декодирования); нужны, чтобы карточки сразу имели нужную высоту
    nonisolated static func quickAspect(of url: URL) -> CGFloat? {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary),
              let p = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any],
              let w = p[kCGImagePropertyPixelWidth] as? Double,
              let h = p[kCGImagePropertyPixelHeight] as? Double, w > 0, h > 0 else { return nil }
        let orientation = (p[kCGImagePropertyOrientation] as? Int) ?? 1
        let swapped = (5...8).contains(orientation)      // кадр повёрнут на 90°
        return CGFloat(swapped ? h / w : w / h)
    }

    // MARK: Рендер

    private func render(_ url: URL, px: Int) -> NSImage? {
        let file = diskFile(url, px: px)
        var cg = Self.readDecoded(file)
        if cg == nil {
            cg = Self.generate(url, px: px)
            if let cg, px <= 1024 { Self.writeJPEG(cg, to: file) }
        }
        guard let cg else { return nil }
        return NSImage(cgImage: cg, size: NSSize(width: Double(cg.width) / 2, height: Double(cg.height) / 2))
    }

    /// Файл миниатюры на диске: имя зависит от пути, даты изменения, размера файла и размера превью
    private func diskFile(_ url: URL, px: Int) -> URL {
        let v = try? url.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey])
        let stamp = "\(url.path)|\(v?.contentModificationDate?.timeIntervalSince1970 ?? 0)|\(v?.fileSize ?? 0)|\(px)"
        return diskDir.appendingPathComponent(Self.stableHash(stamp) + ".jpg")
    }

    /// Стабильный хэш (FNV-1a): встроенный hashValue меняется при каждом запуске
    private static func stableHash(_ s: String) -> String {
        var h: UInt64 = 0xcbf29ce484222325
        for b in s.utf8 { h = (h ^ UInt64(b)) &* 0x100000001b3 }
        return String(h, radix: 16)
    }

    private static func generate(_ url: URL, px: Int) -> CGImage? {
        let ext = url.pathExtension.lowercased()
        if ext == "mov" || ext == "mp4" {
            let gen = AVAssetImageGenerator(asset: AVURLAsset(url: url))
            gen.appliesPreferredTrackTransform = true
            gen.maximumSize = CGSize(width: px, height: px)
            return try? gen.copyCGImage(at: CMTime(seconds: 0.1, preferredTimescale: 600), actualTime: nil)
        }
        guard let src = CGImageSourceCreateWithURL(url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary) else {
            return nil
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: px,
            kCGImageSourceShouldCacheImmediately: true,      // декодируем сразу, в фоновом потоке
        ]
        return CGImageSourceCreateThumbnailAtIndex(src, 0, options as CFDictionary)
    }

    private static func readDecoded(_ file: URL) -> CGImage? {
        guard FileManager.default.fileExists(atPath: file.path),
              let src = CGImageSourceCreateWithURL(file as CFURL, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(src, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary)
    }

    private static func pixelDimensions(of file: URL) -> CGSize? {
        guard let src = CGImageSourceCreateWithURL(file as CFURL, nil),
              let p = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any],
              let w = p[kCGImagePropertyPixelWidth] as? Int,
              let h = p[kCGImagePropertyPixelHeight] as? Int else { return nil }
        return CGSize(width: w, height: h)
    }

    private static func writeJPEG(_ cg: CGImage, to file: URL) {
        guard let dest = CGImageDestinationCreateWithURL(file as CFURL, UTType.jpeg.identifier as CFString, 1, nil) else { return }
        CGImageDestinationAddImage(dest, cg, [kCGImageDestinationLossyCompressionQuality: 0.82] as CFDictionary)
        CGImageDestinationFinalize(dest)
    }

    /// Удаляет миниатюры, которые не использовались больше 30 дней
    private static func pruneDisk(_ dir: URL) {
        let limit = Date().addingTimeInterval(-30 * 24 * 3600)
        let files = (try? FileManager.default.contentsOfDirectory(
            at: dir, includingPropertiesForKeys: [.contentAccessDateKey, .contentModificationDateKey])) ?? []
        for f in files {
            let v = try? f.resourceValues(forKeys: [.contentAccessDateKey, .contentModificationDateKey])
            let last = max(v?.contentAccessDate ?? .distantPast, v?.contentModificationDate ?? .distantPast)
            if last < limit { try? FileManager.default.removeItem(at: f) }
        }
    }
}

/// Загрузка изображения в оригинальном разрешении (для редактора файла).
enum FullImageLoader {
    static func load(url: URL, kind: MediaKind) async -> NSImage? {
        await Task.detached(priority: .userInitiated) { () -> NSImage? in
            kind == .photo ? loadPhoto(url) : loadVideoFrame(url)
        }.value
    }

    /// Полное разрешение с учётом ориентации (поворота) из EXIF
    private static func loadPhoto(_ url: URL) -> NSImage? {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        var maxDim = 16384
        if let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any],
           let w = props[kCGImagePropertyPixelWidth] as? Int,
           let h = props[kCGImagePropertyPixelHeight] as? Int {
            maxDim = max(w, h)
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxDim,
            kCGImageSourceShouldCacheImmediately: true,
        ]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, options as CFDictionary) else { return nil }
        return NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
    }

    /// Кадр видео в родном размере
    private static func loadVideoFrame(_ url: URL) -> NSImage? {
        let gen = AVAssetImageGenerator(asset: AVURLAsset(url: url))
        gen.appliesPreferredTrackTransform = true
        guard let cg = try? gen.copyCGImage(at: CMTime(seconds: 0.1, preferredTimescale: 600), actualTime: nil) else {
            return nil
        }
        return NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
    }
}
