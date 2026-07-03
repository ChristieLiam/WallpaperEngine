import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        // Must happen before anything else could touch the Aerial store, so
        // this snapshot is trustworthy as "the user's original wallpaper".
        LockScreenSyncCoordinator.shared.captureBaselineIfNeeded()

        DisplayReconciler.shared.start()
        PlaybackPauseController.shared.start()
        PlaylistController.shared.start()

        Task {
            await LockScreenSyncCoordinator.shared.reapplyLastSyncedItem()
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationWillTerminate(_ notification: Notification) {
        LockScreenSyncCoordinator.shared.revertForQuit()
    }
}
