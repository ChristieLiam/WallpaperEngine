import SwiftUI

struct PlaylistCardView: View {
    let playlist: Playlist
    private var store = LibraryStore.shared

    // A private stored property (`store`) makes the synthesized memberwise
    // init private too, so it must be spelled out explicitly to stay
    // callable from other files (e.g. PlaylistView's ForEach).
    init(playlist: Playlist) {
        self.playlist = playlist
    }

    private var firstItem: WallpaperItem? {
        guard let firstID = playlist.itemIDs.first else { return nil }
        return store.items.first(where: { $0.id == firstID })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack(alignment: .topTrailing) {
                // Same GeometryReader-pinned-frame pattern as LibraryGridItemView
                // — avoids the resize glitch a plain aspectRatio+overlay had.
                GeometryReader { proxy in
                    Group {
                        if let firstItem, let image = ThumbnailImageCache.shared.image(for: firstItem.thumbnailFileURL) {
                            Image(nsImage: image)
                                .resizable()
                                .aspectRatio(contentMode: .fill)
                        } else {
                            Color.clear.overlay {
                                Image(systemName: "repeat")
                                    .font(.largeTitle)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .frame(width: proxy.size.width, height: proxy.size.height)
                    .clipped()
                }
                .aspectRatio(16.0 / 10.0, contentMode: .fit)
                .background(.thinMaterial)
                .clipShape(.rect(cornerRadius: 12))

                if playlist.isEnabled {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.caption)
                        .padding(6)
                        .glassEffect(.regular, in: .circle)
                        .foregroundStyle(.green)
                        .padding(6)
                }
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(playlist.name)
                    .font(.subheadline)
                    .lineLimit(1)
                Text("\(playlist.itemIDs.count) wallpaper\(playlist.itemIDs.count == 1 ? "" : "s")")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(10)
        .background {
            RoundedRectangle(cornerRadius: 16)
                .fill(.regularMaterial)
        }
    }
}
