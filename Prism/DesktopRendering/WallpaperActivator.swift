import AppKit

/// Applies a wallpaper to every connected display and, for videos, syncs
/// the lock screen too. Shared by the manual "Set as Wallpaper" action and
/// the playlist rotation engine so there's one place that defines what
/// "activating" a wallpaper means.
@MainActor
enum WallpaperActivator {
    /// `disablingPlaylists` is true for manual activation (e.g. the Library's
    /// "Set as Wallpaper" button) so picking a specific wallpaper overrides
    /// whatever playlist was running. The playlist engine itself passes
    /// false — its own rotation calls must not turn itself off.
    @discardableResult
    static func activate(_ item: WallpaperItem, disablingPlaylists: Bool = true) async -> Result<Void, Error> {
        if disablingPlaylists {
            LibraryStore.shared.disableAllPlaylists()
            PlaylistController.shared.reconfigure()
        }

        for screen in NSScreen.screens {
            DesktopWindowController.shared.setWallpaper(fileURL: item.transcodedFileURL, on: screen)
            LibraryStore.shared.setAssignment(
                DisplayAssignment(displayID: String(screen.displayID), wallpaperItemID: item.id, appliesToAllSpaces: true)
            )
        }

        guard item.kind == .video else { return .success(()) }

        do {
            try await LockScreenSyncCoordinator.shared.sync(item: item)
            return .success(())
        } catch {
            return .failure(error)
        }
    }
}
