import SwiftUI

struct MenuBarView: View {
    @Environment(\.openWindow) private var openWindow
    private var store = LibraryStore.shared
    @State private var isPaused = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Prism")
                .font(.headline)

            if let activeItem {
                Text(activeItem.title)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                Text("No wallpaper set")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Button {
                isPaused.toggle()
                PlaybackPauseController.shared.setManualPause(isPaused)
            } label: {
                Label(isPaused ? "Play" : "Pause", systemImage: isPaused ? "play.fill" : "pause.fill")
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Divider()

            if !store.playlists.isEmpty {
                Menu("Playlists") {
                    ForEach(store.playlists) { playlist in
                        Button {
                            togglePlaylist(playlist)
                        } label: {
                            if playlist.isEnabled {
                                Label(playlist.name, systemImage: "checkmark")
                            } else {
                                Text(playlist.name)
                            }
                        }
                    }
                }
            }

            if !recentItems.isEmpty {
                Menu("Recent Wallpapers") {
                    ForEach(recentItems) { item in
                        Button(item.title) {
                            Task { await WallpaperActivator.activate(item) }
                        }
                    }
                }
            }

            Divider()

            Button("Open Prism…") {
                openWindow(id: "main")
                NSApp.activate(ignoringOtherApps: true)
            }

            Button("Quit") {
                NSApp.terminate(nil)
            }
        }
        .padding(16)
        .frame(width: 260)
        .glassEffect(.regular, in: .rect(cornerRadius: 16))
    }

    private var activeItem: WallpaperItem? {
        guard let assignment = store.displayAssignments.first else { return nil }
        return store.items.first(where: { $0.id == assignment.wallpaperItemID })
    }

    private var recentItems: [WallpaperItem] {
        Array(store.items.sorted(by: { $0.importedAt > $1.importedAt }).prefix(5))
    }

    private func togglePlaylist(_ playlist: Playlist) {
        let enabling = !playlist.isEnabled
        store.setPlaylistEnabled(playlist.id, enabled: enabling)
        if enabling {
            PlaylistController.shared.activateNowIfEnabled(playlist.id)
        } else {
            PlaylistController.shared.reconfigure()
        }
    }
}

#Preview {
    MenuBarView()
}
