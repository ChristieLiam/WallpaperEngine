import Foundation

/// A target size cap for transcoding, expressed as a max long-edge dimension.
/// Aspect ratio is always preserved — this never stretches or crops.
enum TranscodeResolution: String, CaseIterable, Identifiable, Codable {
    case original
    case uhd4K
    case qhd1440p
    case fullHD1080p
    case hd720p

    var id: String { rawValue }

    var label: String {
        switch self {
        case .original: "Original"
        case .uhd4K: "4K (3840px)"
        case .qhd1440p: "1440p (2560px)"
        case .fullHD1080p: "1080p (1920px)"
        case .hd720p: "720p (1280px)"
        }
    }

    /// Max long-edge dimension in pixels, or nil to keep the source's native size.
    var maxLongEdge: CGFloat? {
        switch self {
        case .original: nil
        case .uhd4K: 3840
        case .qhd1440p: 2560
        case .fullHD1080p: 1920
        case .hd720p: 1280
        }
    }
}
