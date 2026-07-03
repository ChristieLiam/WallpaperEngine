import SwiftUI

struct DisplayAssignmentView: View {
    private var store = LibraryStore.shared

    var body: some View {
        ForEach(NSScreen.screens, id: \.displayID) { screen in
            Picker(screen.localizedName, selection: binding(for: screen)) {
                Text("None").tag(UUID?.none)
                ForEach(store.items) { item in
                    Text(item.title).tag(UUID?.some(item.id))
                }
            }
        }
    }

    private func binding(for screen: NSScreen) -> Binding<UUID?> {
        Binding(
            get: {
                store.displayAssignments.first(where: { $0.displayID == String(screen.displayID) })?.wallpaperItemID
            },
            set: { newValue in
                guard let newValue, let item = store.items.first(where: { $0.id == newValue }) else { return }
                DesktopWindowController.shared.setWallpaper(fileURL: item.transcodedFileURL, on: screen)
                store.setAssignment(
                    DisplayAssignment(displayID: String(screen.displayID), wallpaperItemID: newValue, appliesToAllSpaces: true)
                )
            }
        )
    }
}
