import SwiftUI

struct LibraryGridItemView: View {
    let item: WallpaperItem
    @State private var isHovering = false
    private var store = LibraryStore.shared

    // A private stored property (`store`) makes the synthesized memberwise
    // init private too, so it must be spelled out explicitly to stay
    // callable from other files (e.g. LibraryView's ForEach).
    init(item: WallpaperItem) {
        self.item = item
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack(alignment: .top) {
                // GeometryReader gives both branches below the exact same
                // explicit pixel frame, so swapping between the static
                // thumbnail and the NSViewRepresentable video preview on
                // hover can't cause a resize pop from differing intrinsic
                // content sizes.
                GeometryReader { proxy in
                    Group {
                        if isHovering && item.kind == .video {
                            LoopingVideoPreview(url: item.transcodedFileURL)
                        } else if let image = ThumbnailImageCache.shared.image(for: item.thumbnailFileURL) {
                            Image(nsImage: image)
                                .resizable()
                                .aspectRatio(contentMode: .fill)
                        } else {
                            Color.clear.overlay {
                                Image(systemName: "photo")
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

                HStack {
                    if store.isActive(itemID: item.id) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.caption)
                            .padding(6)
                            .glassEffect(.regular, in: .circle)
                            .foregroundStyle(.green)
                    }

                    Spacer()

                    Image(systemName: item.kind == .video ? "video.fill" : "photo.fill")
                        .font(.caption)
                        .padding(6)
                        .glassEffect(.regular, in: .circle)
                }
                .padding(6)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .font(.subheadline)
                    .lineLimit(1)
                if !item.creator.isEmpty {
                    Text(item.creator)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        }
        .padding(10)
        .background {
            RoundedRectangle(cornerRadius: 16)
                .fill(.regularMaterial)
        }
        .onHover { hovering in
            isHovering = hovering
        }
    }
}
