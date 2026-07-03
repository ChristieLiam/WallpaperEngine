import AVFoundation
import UniformTypeIdentifiers

enum ImportValidationError: LocalizedError {
    case unsupportedType
    case noPlayableVideoTrack

    var errorDescription: String? {
        switch self {
        case .unsupportedType:
            "Unsupported file type. Import a video (mp4, mov, m4v) or image (png, jpg, heic)."
        case .noPlayableVideoTrack:
            "This file doesn't contain a playable video track."
        }
    }
}

enum ImportValidator {
    private static let supportedImageExtensions: Set<String> = ["png", "jpg", "jpeg", "heic"]
    private static let supportedVideoExtensions: Set<String> = ["mp4", "mov", "m4v"]

    static func validate(fileAt url: URL) async throws -> WallpaperKind {
        let ext = url.pathExtension.lowercased()

        if supportedImageExtensions.contains(ext) {
            return .image
        }

        guard supportedVideoExtensions.contains(ext) else {
            throw ImportValidationError.unsupportedType
        }

        let asset = AVURLAsset(url: url)
        let tracks = try await asset.loadTracks(withMediaType: .video)
        guard !tracks.isEmpty else {
            throw ImportValidationError.noPlayableVideoTrack
        }
        return .video
    }
}
