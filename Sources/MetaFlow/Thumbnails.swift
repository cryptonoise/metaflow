import SwiftUI
import AppKit
import QuickLookThumbnailing

/// Загрузка миниатюр с кэшем в памяти (NSCache с лимитом ~256 МБ).
/// Системный QuickLook сам кэширует миниатюры на диске, поэтому повторные запросы быстрые.
final class ThumbnailLoader {
    static let shared = ThumbnailLoader()
    private let cache = NSCache<NSString, NSImage>()

    private init() {
        cache.totalCostLimit = 256 * 1024 * 1024
    }

    private func key(_ url: URL, _ w: Int) -> NSString { "\(url.path)|\(w)" as NSString }

    func cached(_ url: URL, width w: Int) -> NSImage? {
        cache.object(forKey: key(url, w))
    }

    func load(_ url: URL, width w: Int) async -> NSImage? {
        if let c = cached(url, width: w) { return c }

        let req = QLThumbnailGenerator.Request(
            fileAt: url, size: CGSize(width: w, height: w * 3 / 4), scale: 2,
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
}
