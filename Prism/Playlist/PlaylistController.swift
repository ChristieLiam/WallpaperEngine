import AppKit

/// Drives rotation for whichever playlist is currently enabled (only one can
/// be, at a time — see LibraryStore.setPlaylistEnabled). Restarts from the
/// beginning of the list on every app launch — position isn't persisted
/// across relaunches, keeping this simple.
@MainActor
final class PlaylistController {
    static let shared = PlaylistController()

    private var currentIndex = 0
    private var activePlaylistID: UUID?
    private var timerTask: Task<Void, Never>?
    private var wakeObserver: NSObjectProtocol?

    private init() {}

    func start() {
        guard wakeObserver == nil else { return }
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.screensDidWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.handleDisplayWake()
            }
        }
        reconfigure()
    }

    /// Call the moment a playlist is turned on, so it takes over immediately
    /// instead of waiting for the first tick — this is what makes enabling a
    /// playlist visibly override whatever wallpaper was manually active.
    func activateNowIfEnabled(_ playlistID: UUID) {
        guard let playlist = LibraryStore.shared.playlists.first(where: { $0.id == playlistID && $0.isEnabled }),
              let itemID = playlist.itemIDs.first,
              let item = LibraryStore.shared.items.first(where: { $0.id == itemID }) else {
            reconfigure()
            return
        }

        activePlaylistID = playlist.id
        currentIndex = 0
        Task {
            await WallpaperActivator.activate(item, disablingPlaylists: false)
        }
        reconfigure()
    }

    /// Call whenever any playlist's enabled state, trigger, or item list changes.
    func reconfigure() {
        timerTask?.cancel()
        timerTask = nil

        guard let playlist = enabledPlaylist, !playlist.itemIDs.isEmpty,
              case .interval(let seconds) = playlist.trigger else { return }

        if activePlaylistID != playlist.id {
            currentIndex = 0
        }
        activePlaylistID = playlist.id

        timerTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(seconds))
                guard !Task.isCancelled else { break }
                self?.advance()
            }
        }
    }

    private var enabledPlaylist: Playlist? {
        LibraryStore.shared.playlists.first(where: { $0.isEnabled })
    }

    private func handleDisplayWake() {
        guard let playlist = enabledPlaylist, !playlist.itemIDs.isEmpty,
              case .displayWake = playlist.trigger else { return }
        advance()
    }

    private func advance() {
        guard let playlist = enabledPlaylist, !playlist.itemIDs.isEmpty else { return }

        currentIndex = nextIndex(for: playlist)
        let itemID = playlist.itemIDs[currentIndex]
        guard let item = LibraryStore.shared.items.first(where: { $0.id == itemID }) else { return }

        Task {
            await WallpaperActivator.activate(item, disablingPlaylists: false)
        }
    }

    private func nextIndex(for playlist: Playlist) -> Int {
        guard playlist.itemIDs.count > 1 else { return 0 }
        guard playlist.isShuffled else {
            return (currentIndex + 1) % playlist.itemIDs.count
        }
        var candidate = Int.random(in: 0..<playlist.itemIDs.count)
        while candidate == currentIndex {
            candidate = Int.random(in: 0..<playlist.itemIDs.count)
        }
        return candidate
    }
}
