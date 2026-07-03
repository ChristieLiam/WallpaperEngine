import SwiftUI

struct LibraryView: View {
    private var store = LibraryStore.shared
    @State private var selectedItem: WallpaperItem?
    @State private var searchText = ""
    @State private var resolutionFilter: TranscodeResolution?

    private let columns = [GridItem(.adaptive(minimum: 200), spacing: 24)]

    private var filteredItems: [WallpaperItem] {
        store.items.filter { item in
            let matchesSearch = searchText.isEmpty
                || item.title.localizedCaseInsensitiveContains(searchText)
                || item.creator.localizedCaseInsensitiveContains(searchText)
            let matchesResolution = resolutionFilter == nil || item.resolution == resolutionFilter
            return matchesSearch && matchesResolution
        }
    }

    var body: some View {
        Group {
            if store.items.isEmpty {
                ContentUnavailableView(
                    "No Wallpapers Yet",
                    systemImage: "photo.on.rectangle.angled",
                    description: Text("Import a video or image from the Upload tab to get started.")
                )
            } else if filteredItems.isEmpty {
                ContentUnavailableView.search(text: searchText)
            } else {
                ScrollView {
                    LazyVGrid(columns: columns, spacing: 24) {
                        ForEach(filteredItems) { item in
                            LibraryGridItemView(item: item)
                                .onTapGesture { selectedItem = item }
                        }
                    }
                    .padding(24)
                }
            }
        }
        .navigationTitle("Library")
        .searchable(text: $searchText, prompt: "Search by name or creator")
        .toolbar {
            ToolbarItem {
                Menu {
                    Button("All Resolutions") { resolutionFilter = nil }
                    Divider()
                    ForEach(TranscodeResolution.allCases) { option in
                        Button {
                            resolutionFilter = option
                        } label: {
                            if resolutionFilter == option {
                                Label(option.label, systemImage: "checkmark")
                            } else {
                                Text(option.label)
                            }
                        }
                    }
                } label: {
                    Label(
                        "Filter",
                        systemImage: resolutionFilter == nil
                            ? "line.3.horizontal.decrease.circle"
                            : "line.3.horizontal.decrease.circle.fill"
                    )
                }
            }
        }
        .sheet(item: $selectedItem) { item in
            WallpaperDetailView(item: item)
        }
    }
}

#Preview {
    LibraryView()
}
