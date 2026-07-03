import Foundation
import os

/// Behind a protocol so the concrete Aerial-store implementation can be
/// swapped or disabled without touching UI code — this mechanism is
/// unsupported/undocumented and could break on a future macOS update.
@MainActor
protocol LockScreenSyncing {
    func validateEnvironment() -> Result<Void, LockScreenSyncError>
    func sync(item: WallpaperItem) async throws
    func turnOffLockScreenSync() throws
}

@MainActor
final class LockScreenSyncCoordinator: LockScreenSyncing {
    static let shared = LockScreenSyncCoordinator()

    private let locator = AerialStoreLocator()
    private lazy var backup = AerialStoreBackup(locator: locator)
    private lazy var entriesPatcher = AerialEntriesPatcher(locator: locator)
    private lazy var indexPatcher = AerialIndexPatcher(locator: locator)
    private lazy var assetInstaller = AerialAssetInstaller(locator: locator)
    private let reloader = WallpaperAgentReloader()

    private init() {}

    func validateEnvironment() -> Result<Void, LockScreenSyncError> {
        locator.validateEnvironment()
    }

    /// Captures the very first pre-Prism baseline, if one hasn't been taken
    /// yet. Call this at app launch, before anything else could touch the
    /// Aerial store — that's what makes it a trustworthy "your original
    /// wallpaper" snapshot rather than whatever Prism last left behind.
    func captureBaselineIfNeeded() {
        try? backup.backupIfNeeded()
    }

    /// Re-applies whichever item was synced to the lock screen when Prism
    /// last quit. Call once at launch, after `captureBaselineIfNeeded()`.
    private static let logger = Logger(subsystem: "com.liamchristie.prism", category: "LockScreenSync")

    func reapplyLastSyncedItem() async {
        guard let item = LibraryStore.shared.items.first(where: { $0.isSyncedToLockScreen }) else { return }
        do {
            try await sync(item: item)
        } catch {
            Self.logger.error("Failed to reapply lock screen sync on launch: \(error.localizedDescription)")
        }
    }

    /// Syncs the given item to the lock screen. Per Milestone 0 findings,
    /// desktop, lock screen, and screensaver share the same Aerial node, so
    /// this also becomes the active screensaver/aerial wallpaper.
    func sync(item: WallpaperItem) async throws {
        guard item.kind == .video else {
            throw LockScreenSyncError.imageNotSupported
        }
        if case .failure(let error) = validateEnvironment() {
            throw error
        }

        try backup.backupIfNeeded()

        // Clean up whatever any item previously installed, so the store
        // doesn't accumulate orphaned video files — v1 syncs one at a time.
        for previouslySynced in LibraryStore.shared.items where previouslySynced.lockScreenAssetID != nil {
            assetInstaller.removeAsset(assetID: previouslySynced.lockScreenAssetID!)
            var cleared = previouslySynced
            cleared.isSyncedToLockScreen = false
            cleared.lockScreenAssetID = nil
            LibraryStore.shared.update(cleared)
        }

        let assetID = UUID()
        let installed = try assetInstaller.install(
            assetID: assetID,
            videoSourceURL: item.transcodedFileURL,
            thumbnailSourceURL: item.thumbnailFileURL
        )

        try entriesPatcher.upsertAsset(
            assetID: assetID,
            title: item.title,
            videoFileURL: installed.video,
            thumbnailFileURL: installed.thumbnail
        )

        try indexPatcher.applyAssetID(assetID)
        try reloader.reload()

        var synced = item
        synced.isSyncedToLockScreen = true
        synced.lockScreenAssetID = assetID
        LibraryStore.shared.update(synced)
    }

    /// Reverts to the pre-Prism baseline when the app quits, WITHOUT
    /// forgetting which item was synced — so your normal wallpaper shows up
    /// the moment Prism isn't running, and comes back automatically next
    /// time you launch it. This is what makes Prism's lock screen sync feel
    /// like the desktop overlay: only in effect while Prism is running.
    func revertForQuit() {
        try? backup.restore()
        try? reloader.reload()
    }

    /// The user-facing "stop managing my lock screen" action — reverts to
    /// the pre-Prism baseline AND forgets what was synced, so nothing gets
    /// reapplied on the next launch either.
    func turnOffLockScreenSync() throws {
        try backup.restore()
        try reloader.reload()

        for item in LibraryStore.shared.items where item.isSyncedToLockScreen {
            if let assetID = item.lockScreenAssetID {
                assetInstaller.removeAsset(assetID: assetID)
            }
            var cleared = item
            cleared.isSyncedToLockScreen = false
            cleared.lockScreenAssetID = nil
            LibraryStore.shared.update(cleared)
        }
    }
}
