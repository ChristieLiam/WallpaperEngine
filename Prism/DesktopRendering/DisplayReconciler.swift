import AppKit

/// Reacts to display connect/disconnect by tearing down windows for removed
/// screens and creating windows for newly-added ones. Deliberately does NOT
/// touch already-active displays on every screen-parameter change, so an
/// external monitor flicker doesn't restart playback on the built-in display.
@MainActor
final class DisplayReconciler {
    static let shared = DisplayReconciler()

    private var observer: NSObjectProtocol?

    private init() {}

    func start() {
        guard observer == nil else { return }
        observer = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            // Safe: registered with queue: .main, so this always runs on the main thread.
            MainActor.assumeIsolated {
                self?.reconcile()
            }
        }
        reconcile()
    }

    func reconcile() {
        let currentScreens = NSScreen.screens
        let currentIDs = Set(currentScreens.map(\.displayID))
        let activeIDs = DesktopWindowController.shared.activeDisplayIDs

        for staleID in activeIDs.subtracting(currentIDs) {
            DesktopWindowController.shared.tearDownWindow(for: staleID)
        }

        let newScreens = currentScreens.filter { !activeIDs.contains($0.displayID) }
        for screen in newScreens {
            guard let fileURL = wallpaperFileURL(for: screen) else { continue }
            DesktopWindowController.shared.setWallpaper(fileURL: fileURL, on: screen)
        }
    }

    /// Looks up this screen's explicit assignment, falling back to whatever
    /// the first configured display is showing so a newly-connected monitor
    /// doesn't come up blank.
    private func wallpaperFileURL(for screen: NSScreen) -> URL? {
        let store = LibraryStore.shared
        let displayIDString = String(screen.displayID)

        if let assignment = store.displayAssignments.first(where: { $0.displayID == displayIDString }),
           let item = store.items.first(where: { $0.id == assignment.wallpaperItemID }) {
            return item.transcodedFileURL
        }

        if let fallbackAssignment = store.displayAssignments.first,
           let item = store.items.first(where: { $0.id == fallbackAssignment.wallpaperItemID }) {
            return item.transcodedFileURL
        }

        return nil
    }
}
