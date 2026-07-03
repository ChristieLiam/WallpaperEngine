import Foundation

enum WallpaperKind: String, Codable {
    case video
    case image
}

struct WallpaperItem: Codable, Identifiable, Hashable {
    let id: UUID
    var title: String
    var creator: String
    var kind: WallpaperKind
    var sourceFileName: String
    /// Retained so resolution can be changed later by re-transcoding from
    /// scratch. May no longer exist on disk if the user moved/deleted the
    /// original after importing — callers must handle that.
    var originalSourceURL: URL
    var resolution: TranscodeResolution
    var transcodedFileURL: URL
    var thumbnailFileURL: URL
    var importedAt: Date
    var metadata: ImportMetadata
    var isSyncedToLockScreen: Bool
    var lockScreenAssetID: UUID?
}
