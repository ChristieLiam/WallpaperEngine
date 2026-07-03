import Foundation

/// Copies an already-transcoded HEVC video + thumbnail into the Aerial
/// store's videos/thumbnails directories. No separate lock-screen-specific
/// transcode is needed — the same HEVC output used for the desktop window
/// is the format confirmed working here (see Milestone 0 findings).
struct AerialAssetInstaller {
    private let locator: AerialStoreLocator

    init(locator: AerialStoreLocator) {
        self.locator = locator
    }

    /// Returns the installed file URLs (inside the Aerial store), for use in
    /// entries.json's absolute file:// paths.
    func install(assetID: UUID, videoSourceURL: URL, thumbnailSourceURL: URL) throws -> (video: URL, thumbnail: URL) {
        try FileManager.default.createDirectory(at: locator.videosDirectory, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: locator.thumbnailsDirectory, withIntermediateDirectories: true)

        let videoDestination = locator.videosDirectory.appendingPathComponent("\(assetID.uuidString).mov")
        let thumbnailDestination = locator.thumbnailsDirectory.appendingPathComponent("\(assetID.uuidString).png")

        if FileManager.default.fileExists(atPath: videoDestination.path) {
            try FileManager.default.removeItem(at: videoDestination)
        }
        if FileManager.default.fileExists(atPath: thumbnailDestination.path) {
            try FileManager.default.removeItem(at: thumbnailDestination)
        }

        try FileManager.default.copyItem(at: videoSourceURL, to: videoDestination)
        try FileManager.default.copyItem(at: thumbnailSourceURL, to: thumbnailDestination)

        return (videoDestination, thumbnailDestination)
    }

    func removeAsset(assetID: UUID) {
        let videoURL = locator.videosDirectory.appendingPathComponent("\(assetID.uuidString).mov")
        let thumbnailURL = locator.thumbnailsDirectory.appendingPathComponent("\(assetID.uuidString).png")
        try? FileManager.default.removeItem(at: videoURL)
        try? FileManager.default.removeItem(at: thumbnailURL)
    }
}
