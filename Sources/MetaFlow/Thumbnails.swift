import SwiftUI
import AppKit
import QuickLookThumbnailing
import ImageIO
import AVFoundation

/// Загрузка миниатюр с кэшем в памяти (NSCache с лимитом ~256 МБ).
/// Системный QuickLook сам кэширует миниатюры на диске, поэтому повторные запросы быстрые.
final class ThumbnailLoader: @unchecked Sendable {
    static let shared = ThumbnailLoader()
    private let cache = NSCache<NSString, NSImage>()

    private init() {
        cache.totalCostLimit = 256 * 1024 * 1024
    }

    private func key(_ url: URL, _ w: Int) -> NSString { "\(url.path)|\(w)" as NSString }

    func cached(_ url: URL, width w: Int) -> NSImage? {
        cache.object(forKey: key(url, w))
    }

    /// `fitting`: превью для карточек — вписывается в квадрат побольше, чтобы вертикальные кадры были чёткими
    func load(_ url: URL, width w: Int, fitting: Bool = false) async -> NSImage? {
        if let c = cached(url, width: w) { return c }

        let bound = fitting ? CGSize(width: Double(w) * 1.4, height: Double(w) * 1.4)
                            : CGSize(width: w, height: w * 3 / 4)
        let req = QLThumbnailGenerator.Request(
            fileAt: url, size: bound, scale: 2,
            representationTypes: .thumbnail)

        let image: NSImage? = await withTaskCancellationHandler {
            await withCheckedContinuation { (cont: CheckedContinuation<NSImage?, Never>) in
                QLThumbnailGenerator.shared.generateBestRepresentation(for: req) { rep, _ in
                    guard let cg = rep?.cgImage else {
                        cont.resume(returning: nil)
                        return
                    }
                    cont.resume(returning: NSImage(
                        cgImage: cg, size: NSSize(width: Double(cg.width) / 2, height: Double(cg.height) / 2)))
                }
            }
        } onCancel: {
            QLThumbnailGenerator.shared.cancel(req)
        }

        if let image {
            let cost = Int(image.size.width * image.size.height) * 16   // @2x, 4 байта на пиксель
            cache.setObject(image, forKey: key(url, w), cost: cost)
        }
        return image
    }

    /// Фоновая подгрузка миниатюр (по одной), чтобы прокрутка не ждала загрузку
    func prefetch(_ urls: [URL], width w: Int) {
        let todo = urls.filter { cached($0, width: w) == nil }
        guard !todo.isEmpty else { return }
        Task.detached(priority: .utility) { [self] in
            for u in todo {
                if Task.isCancelled { return }
                _ = await self.load(u, width: w, fitting: true)
            }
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
