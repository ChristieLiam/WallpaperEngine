import SwiftUI

struct PlaylistDetailView: View {
    let playlistID: UUID

    @Environment(\.dismiss) private var dismiss
    private var store = LibraryStore.shared
    @State private var name: String
    @State private var showingAddSheet = false

    private enum TriggerKind: Hashable {
        case interval
        case displayWake
    }

    init(playlistID: UUID) {
        self.playlistID = playlistID
        _name = State(initialValue: LibraryStore.shared.playlists.first(where: { $0.id == playlistID })?.name ?? "")
    }

    private var playlist: Playlist? {
        store.playlists.first(where: { $0.id == playlistID })
    }

    private var playlistItems: [WallpaperItem] {
        guard let playlist else { return [] }
        return playlist.itemIDs.compactMap { id in store.items.first(where: { $0.id == id }) }
    }

    private var availableItems: [WallpaperItem] {
        guard let playlist else { return [] }
        return store.items.filter { !playlist.itemIDs.contains($0.id) }
    }

    var body: some View {
        Group {
            if let playlist {
                List {
                    Section {
                        LabeledContent("Name") {
                            InlineEditableField(label: "Name", text: $name) {
                                var updated = playlist
                                updated.name = name
                                store.updatePlaylist(updated)
                            }
                        }

                        HStack {
                            Button(playlist.isEnabled ? "Deactivate Playlist" : "Activate Playlist") {
                                let enabling = !playlist.isEnabled
                                store.setPlaylistEnabled(playlist.id, enabled: enabling)
                                if enabling {
                                    PlaylistController.shared.activateNowIfEnabled(playlist.id)
                                } else {
                                    PlaylistController.shared.reconfigure()
                                }
                            }
                            .disabled(!playlist.isEnabled && playlist.itemIDs.isEmpty)

                            if playlist.isEnabled {
                                Label("Active", systemImage: "checkmark.circle.fill")
                                    .foregroundStyle(.green)
                            }
                        }
                    }

                    Section {
                        Picker("Rotate", selection: triggerKindBinding) {
                            Text("On a Timer").tag(TriggerKind.interval)
                            Text("When Display Wakes").tag(TriggerKind.displayWake)
                        }
                        .pickerStyle(.segmented)

                        if case .interval = playlist.trigger {
                            Picker("Every", selection: intervalBinding) {
                                ForEach(PlaylistInterval.allCases) { option in
                                    Text(option.label).tag(option)
                                }
                            }
                        }

                        Toggle("Shuffle", isOn: shuffleBinding)
                    } header: {
                        Text("Rotation")
                    } footer: {
                        switch playlist.trigger {
                        case .interval:
                            Text("Automatically switches to the next wallpaper on this schedule.")
                        case .displayWake:
                            Text("Advances to the next wallpaper each time your display wakes (lid open, wake from sleep).")
                        }
                    }

                    Section {
                        if playlistItems.isEmpty {
                            Text("No wallpapers added yet.")
                                .foregroundStyle(.secondary)
                        } else {
                            ForEach(playlistItems) { item in
                                HStack(spacing: 10) {
                                    thumbnail(for: item)
                                    Text(item.title)
                                    Spacer()
                                    Button {
                                        store.removeFromPlaylist(playlistID: playlist.id, itemID: item.id)
                                        PlaylistController.shared.reconfigure()
                                    } label: {
                                        Image(systemName: "minus.circle.fill")
                                    }
                                    .buttonStyle(.plain)
                                    .foregroundStyle(.secondary)
                                }
                            }
                            .onMove { source, destination in
                                store.movePlaylistItems(playlistID: playlist.id, fromOffsets: source, toOffset: destination)
                                PlaylistController.shared.reconfigure()
                            }
                        }

                        Button("Add Wallpapers…") {
                            showingAddSheet = true
                        }
                        .disabled(availableItems.isEmpty)
                    } header: {
                        Text("Wallpapers")
                    } footer: {
                        if !playlistItems.isEmpty {
                            Text("Drag to reorder.")
                        }
                    }

                    Section {
                        Button("Delete Playlist", role: .destructive) {
                            store.deletePlaylist(playlist.id)
                            PlaylistController.shared.reconfigure()
                            dismiss()
                        }
                    }
                }
            } else {
                ContentUnavailableView("Playlist Deleted", systemImage: "trash")
            }
        }
        .frame(minWidth: 420, minHeight: 520)
        .overlay(alignment: .topLeading) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.caption.bold())
                    .frame(width: 14, height: 14)
                    .padding(8)
            }
            .buttonStyle(.plain)
            .glassEffect(.regular.interactive(), in: .circle)
            .padding(12)
        }
        .sheet(isPresented: $showingAddSheet) {
            AddToPlaylistView(availableItems: availableItems) { item in
                store.addToPlaylist(playlistID: playlistID, itemID: item.id)
                PlaylistController.shared.reconfigure()
            }
        }
    }

    private var triggerKindBinding: Binding<TriggerKind> {
        Binding(
            get: {
                guard let playlist else { return .interval }
                if case .displayWake = playlist.trigger { return .displayWake }
                return .interval
            },
            set: { newValue in
                guard var updated = playlist else { return }
                switch newValue {
                case .interval:
                    updated.trigger = .interval(seconds: PlaylistInterval.thirtyMinutes.rawValue)
                case .displayWake:
                    updated.trigger = .displayWake
                }
                store.updatePlaylist(updated)
                PlaylistController.shared.reconfigure()
            }
        )
    }

    private var intervalBinding: Binding<PlaylistInterval> {
        Binding(
            get: {
                guard let playlist, case .interval(let seconds) = playlist.trigger else { return .thirtyMinutes }
                return PlaylistInterval(rawValue: seconds) ?? .thirtyMinutes
            },
            set: { newValue in
                guard var updated = playlist else { return }
                updated.trigger = .interval(seconds: newValue.rawValue)
                store.updatePlaylist(updated)
                PlaylistController.shared.reconfigure()
            }
        )
    }

    private var shuffleBinding: Binding<Bool> {
        Binding(
            get: { playlist?.isShuffled ?? false },
            set: { newValue in
                guard var updated = playlist else { return }
                updated.isShuffled = newValue
                store.updatePlaylist(updated)
            }
        )
    }

    @ViewBuilder
    private func thumbnail(for item: WallpaperItem) -> some View {
        Group {
            if let image = ThumbnailImageCache.shared.image(for: item.thumbnailFileURL) {
                Image(nsImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } else {
                Color.secondary.opacity(0.2)
            }
        }
        .frame(width: 44, height: 28)
        .clipShape(.rect(cornerRadius: 6))
    }
}
