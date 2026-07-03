import SwiftUI
import UniformTypeIdentifiers
import AppKit

struct ImportView: View {
    @State private var isTargeted = false
    @State private var viewModel = ImportViewModel()

    var body: some View {
        VStack(spacing: 16) {
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(style: StrokeStyle(lineWidth: 2, dash: [8]))
                .foregroundStyle(isTargeted ? Color.accentColor : Color.secondary.opacity(0.4))
                .overlay {
                    VStack(spacing: 8) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 32))
                        Text("Drop a video or image here")
                        Button("Choose Files…") {
                            presentFilePicker()
                        }
                    }
                    .foregroundStyle(.secondary)
                }
                .glassEffect(.regular, in: .rect(cornerRadius: 16))
                .onDrop(of: [.fileURL], isTargeted: $isTargeted) { providers in
                    handleDrop(providers: providers)
                }

            if !viewModel.tasks.isEmpty {
                ScrollView {
                    ImportProgressView(tasks: viewModel.tasks)
                }
            }
        }
        .padding(24)
        .navigationTitle("Upload")
        .sheet(item: Binding(
            get: { viewModel.pendingConfigQueue.first },
            set: { _ in }
        )) { pending in
            ImportConfigView(
                pending: pending,
                onConfirm: { title, creator, resolution in
                    viewModel.confirmPendingImport(pending, title: title, creator: creator, resolution: resolution)
                },
                onCancel: {
                    viewModel.skipPendingImport(pending)
                }
            )
        }
    }

    private func presentFilePicker() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.allowedContentTypes = [.movie, .mpeg4Movie, .quickTimeMovie, .png, .jpeg, .heic]
        guard panel.runModal() == .OK else { return }
        viewModel.enqueueFiles(at: panel.urls)
    }

    /// Uses the low-level `loadItem(forTypeIdentifier:)` API rather than
    /// `loadObject(ofClass: URL.self)` — the latter's `canLoadObject` check
    /// unreliably returns false for plain Finder file drags on this SDK,
    /// which silently dropped every drag-and-drop import before this fix.
    private func handleDrop(providers: [NSItemProvider]) -> Bool {
        var didAcceptAny = false
        for provider in providers {
            guard provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) else { continue }
            didAcceptAny = true
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                let url: URL? = switch item {
                case let url as URL: url
                case let nsURL as NSURL: nsURL as URL
                case let data as Data: URL(dataRepresentation: data, relativeTo: nil)
                default: nil
                }
                guard let url else { return }
                Task { @MainActor in
                    viewModel.enqueueFiles(at: [url])
                }
            }
        }
        return didAcceptAny
    }
}

#Preview {
    ImportView()
}
