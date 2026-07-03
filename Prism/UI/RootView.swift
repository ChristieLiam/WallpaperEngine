import SwiftUI

enum SidebarSection: String, CaseIterable, Identifiable {
    case library = "Library"
    case upload = "Upload"
    case playlist = "Playlist"
    case settings = "Settings"

    var id: String { rawValue }

    var systemImage: String {
        switch self {
        case .library: "square.grid.2x2"
        case .upload: "square.and.arrow.up"
        case .playlist: "repeat"
        case .settings: "gearshape"
        }
    }
}

struct RootView: View {
    @State private var selection: SidebarSection? = .library

    var body: some View {
        NavigationSplitView {
            List(SidebarSection.allCases, selection: $selection) { section in
                Label(section.rawValue, systemImage: section.systemImage)
                    .tag(section)
            }
            .safeAreaInset(edge: .top) {
                HStack(spacing: 10) {
                    Image("SidebarLogo")
                        .resizable()
                        .renderingMode(.template)
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 28, height: 28)
                    Text("Prism")
                        .font(.title2.weight(.semibold))
                }
                .foregroundStyle(.primary)
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 4)
            }
            .navigationSplitViewColumnWidth(200)
        } detail: {
            
            
            switch selection {
            case .library:
                LibraryView()
            case .upload:
                ImportView()
            case .playlist:
                PlaylistView()
            case .settings:
                SettingsView()
            case nil:
                LibraryView()
            }
        }
        .frame(minWidth: 760, minHeight: 480)
    }
}

#Preview {
    RootView()
}
