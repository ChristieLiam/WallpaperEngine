import SwiftUI

struct AddToPlaylistView: View {
    let availableItems: [WallpaperItem]
    var onAdd: (WallpaperItem) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var addedIDs: Set<UUID> = []

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Add to Playlist")
                    .font(.headline)
                Spacer()
                Button("Done") { dismiss() }
            }
            .padding()

            Divider()

            if availableItems.isEmpty {
                ContentUnavailableView(
                    "Nothing Left to Add",
                    systemImage: "checkmark.circle",
                    description: Text("Every wallpaper in your library is already in the playlist.")
                )
                .frame(maxHeight: .infinity)
            } else {
                List(availableItems) { item in
                    HStack {
                        Text(item.title)
                        Spacer()
                        Button(addedIDs.contains(item.id) ? "Added" : "Add") {
                            onAdd(item)
                            addedIDs.insert(item.id)
                        }
                        .disabled(addedIDs.contains(item.id))
                    }
                }
            }
        }
        .frame(minWidth: 380, minHeight: 420)
    }
}
