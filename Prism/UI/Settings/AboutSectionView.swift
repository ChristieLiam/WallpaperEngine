import SwiftUI

struct AboutSectionView: View {
    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.1.0"
    }

    var body: some View {
        Section("About") {
            HStack(spacing: 16) {
                Image(nsImage: NSApplication.shared.applicationIconImage)
                    .resizable()
                    .frame(width: 56, height: 56)

                VStack(alignment: .leading, spacing: 4) {
                    Text("Prism")
                        .font(.headline)
                    Text("Version \(appVersion)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 4)

            Text("Prism is a personal animated wallpaper app for macOS — live video wallpapers for your desktop and lock screen.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            LabeledContent("Author") {
                Text("Liam Christie")
            }

            Link(destination: URL(string: "https://github.com/ChristieLiam")!) {
                Label("github.com/ChristieLiam", systemImage: "link")
            }
        }
    }
}

#Preview {
    Form {
        AboutSectionView()
    }
    .formStyle(.grouped)
}
