import Foundation

enum LockScreenSyncError: LocalizedError {
    case aerialStoreNotFound
    case indexPlistNotFound
    case entriesJSONNotFound
    case notWritable(String)
    case imageNotSupported

    var errorDescription: String? {
        switch self {
        case .aerialStoreNotFound:
            "macOS's Aerial wallpaper store wasn't found at the expected location."
        case .indexPlistNotFound:
            "Index.plist wasn't found in the Aerial store."
        case .entriesJSONNotFound:
            "entries.json wasn't found in the Aerial store's manifest."
        case .notWritable(let path):
            "\(path) isn't writable."
        case .imageNotSupported:
            "Only videos can be synced to the lock screen — the Aerial mechanism doesn't support still images."
        }
    }
}

/// Resolves and validates paths into macOS's internal, undocumented Aerial
/// wallpaper store. Verified empirically on-device (macOS 26.5.1) against
/// the Backdrop and Wallux apps' real, working installs — see the plan's
/// Milestone 0 findings. This is Apple's store, not this app's own storage
/// (that's ApplicationSupportPaths).
struct AerialStoreLocator {
    let root: URL
    let indexPlistURL: URL
    let indexV2PlistURL: URL
    let entriesJSONURL: URL
    let videosDirectory: URL
    let thumbnailsDirectory: URL

    init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        root = base.appendingPathComponent("com.apple.wallpaper", isDirectory: true)
        indexPlistURL = root.appendingPathComponent("Store/Index.plist")
        indexV2PlistURL = root.appendingPathComponent("Store/Index_v2.plist")
        entriesJSONURL = root.appendingPathComponent("aerials/manifest/entries.json")
        videosDirectory = root.appendingPathComponent("aerials/videos", isDirectory: true)
        thumbnailsDirectory = root.appendingPathComponent("aerials/thumbnails", isDirectory: true)
    }

    /// Checks the environment looks the way it did during Milestone 0's
    /// forensic verification, so the UI can disable lock-screen sync with an
    /// explanation instead of corrupting the store on an unexpected layout
    /// (e.g. after a macOS update that changes the schema).
    func validateEnvironment() -> Result<Void, LockScreenSyncError> {
        let fm = FileManager.default
        guard fm.fileExists(atPath: root.path) else { return .failure(.aerialStoreNotFound) }
        guard fm.fileExists(atPath: indexPlistURL.path) else { return .failure(.indexPlistNotFound) }
        guard fm.fileExists(atPath: entriesJSONURL.path) else { return .failure(.entriesJSONNotFound) }
        guard fm.isWritableFile(atPath: indexPlistURL.path) else { return .failure(.notWritable(indexPlistURL.path)) }
        guard fm.isWritableFile(atPath: entriesJSONURL.path) else { return .failure(.notWritable(entriesJSONURL.path)) }
        return .success(())
    }
}
