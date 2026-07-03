import SwiftUI

struct PlaylistView: View {
    private var store = LibraryStore.shared
    @State private var selectedPlaylist: Playlist?
    @State private var isCreatingPlaylist = false
    @State private var newPlaylistName = ""

    private let columns = [GridItem(.adaptive(minimum: 200), spacing: 24)]

    var body: some View {
        Group {
            if store.playlists.isEmpty {
                ContentUnavailableView(
                    "No Playlists Yet",
                    systemImage: "repeat",
                    description: Text("Create a playlist to automatically rotate through a set of wallpapers.")
                )
            } else {
                ScrollView {
                    LazyVGrid(columns: columns, spacing: 24) {
                        ForEach(store.playlists) { playlist in
                            PlaylistCardView(playlist: playlist)
                                .onTapGesture { selectedPlaylist = playlist }
                        }
                    }
                    .padding(24)
                }
            }
        }
        .navigationTitle("Playlists")
        .toolbar {
            ToolbarItem {
                Button {
                    isCreatingPlaylist = true
                } label: {
                    Label("New Playlist", systemImage: "plus")
                }
            }
        }
        .sheet(item: $selectedPlaylist) { playlist in
            PlaylistDetailView(playlistID: playlist.id)
        }
        .alert("New Playlist", isPresented: $isCreatingPlaylist) {
            TextField("Name", text: $newPlaylistName)
            Button("Cancel", role: .cancel) {
                newPlaylistName = ""
            }
            Button("Create") {
                let name = newPlaylistName.trimmingCharacters(in: .whitespaces)
                let playlist = store.createPlaylist(name: name.isEmpty ? "New Playlist" : name)
                newPlaylistName = ""
                selectedPlaylist = playlist
            }
        }
    }
}

#Preview {
    PlaylistView()
}
