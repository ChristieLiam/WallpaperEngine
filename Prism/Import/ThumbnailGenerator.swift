import AVFoundation
import AppKit

enum ThumbnailError: LocalizedError {
    case decodeFailed
    case encodeFailed

    var errorDescription: String? {
        switch self {
        case .decodeFailed: "Couldn't decode a frame to generate a thumbnail."
        case .encodeFailed: "Couldn't encode the generated thumbnail."
        }
    }
}

enum ThumbnailGenerator {
    /// Thumbnails are for a ~200pt grid card, not full-res previews —
    /// capping this is what keeps every Library grid re-render (e.g. on
    /// sidebar toggle) from decoding multi-megapixel PNGs on the main thread.
    private static let maxDimension: CGFloat = 600

    static func generateThumbnail(for kind: WallpaperKind, sourceURL: URL, destinationURL: URL) async throws {
        let cgImage: CGImage

        switch kind {
        case .video:
            let asset = AVURLAsset(url: sourceURL)
            let duration = try await asset.load(.duration)
            let generator = AVAssetImageGenerator(asset: asset)
            generator.appliesPreferredTrackTransform = true
            generator.maximumSize = CGSize(width: maxDimension, height: maxDimension)
            let time = CMTime(seconds: duration.seconds * 0.1, preferredTimescale: 600)
            cgImage = try await generator.image(at: time).image
        case .image:
            guard let nsImage = NSImage(contentsOf: sourceURL),
                  let decoded = nsImage.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
                throw ThumbnailError.decodeFailed
            }
            cgImage = Self.resized(decoded, maxDimension: maxDimension)
        }

        let rep = NSBitmapImageRep(cgImage: cgImage)
        guard let data = rep.representation(using: .png, properties: [:]) else {
            throw ThumbnailError.encodeFailed
        }
        try data.write(to: destinationURL, options: .atomic)
    }

    private static func resized(_ image: CGImage, maxDimension: CGFloat) -> CGImage {
        let scale = maxDimension / CGFloat(max(image.width, image.height))
        guard scale < 1 else { return image }

        let width = Int(CGFloat(image.width) * scale)
        let height = Int(CGFloat(image.height) * scale)
        guard let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: image.colorSpace ?? CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: image.bitmapInfo.rawValue
        ) else {
            return image
        }
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        return context.makeImage() ?? image
    }
}
