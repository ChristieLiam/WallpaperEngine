import AppKit

/// SwiftUI view bodies re-evaluate often (sidebar toggle, hover, any store
/// change) — without this, every re-evaluation of a Library grid cell was
/// decoding its thumbnail PNG from disk from scratch on the main thread.
/// NSCache is documented as safe for concurrent access from multiple
/// threads, which is what justifies the unchecked assertion here.
final class ThumbnailImageCache: @unchecked Sendable {
    static let shared = ThumbnailImageCache()

    private let cache = NSCache<NSURL, NSImage>()

    private init() {}

    func image(for url: URL) -> NSImage? {
        let key = url as NSURL
        if let cached = cache.object(forKey: key) {
            return cached
        }
        guard let image = NSImage(contentsOf: url) else { return nil }
        cache.setObject(image, forKey: key)
        return image
    }

    func invalidate(_ url: URL) {
        cache.removeObject(forKey: url as NSURL)
    }
}
