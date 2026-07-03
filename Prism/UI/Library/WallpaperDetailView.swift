import SwiftUI
import AVFoundation

struct WallpaperDetailView: View {
    let item: WallpaperItem

    @Environment(\.dismiss) private var dismiss
    @State private var isApplying = false
    @State private var isRetranscoding = false
    @State private var errorMessage: String?
    @State private var title: String
    @State private var creator: String
    @State private var resolution: TranscodeResolution

    private var store = LibraryStore.shared

    // A private stored property (`store`) makes the synthesized memberwise
    // init private too, so it must be spelled out explicitly to stay
    // callable from other files (e.g. LibraryView's .sheet(item:)).
    init(item: WallpaperItem) {
        self.item = item
        _title = State(initialValue: item.title)
        _creator = State(initialValue: item.creator)
        _resolution = State(initialValue: item.resolution)
    }

    var body: some View {
        VStack(spacing: 16) {
            preview
                .frame(height: 280)
                .clipShape(.rect(cornerRadius: 12))

            Form {
                LabeledContent("Name") {
                    InlineEditableField(label: "Name", text: $title, onCommit: commitTitleAndCreator)
                }
                LabeledContent("Creator") {
                    InlineEditableField(label: "Creator", text: $creator, placeholder: "optional", onCommit: commitTitleAndCreator)
                }

                if item.kind == .video {
                    Picker("Resolution", selection: $resolution) {
                        ForEach(TranscodeResolution.allCases) { option in
                            Text(option.label).tag(option)
                        }
                    }
                    .disabled(isRetranscoding)
                    .onChange(of: resolution) { _, newValue in
                        retranscode(to: newValue)
                    }
                } else {
                    LabeledContent("Resolution", value: "\(item.metadata.pixelWidth) × \(item.metadata.pixelHeight)")
                }
            }
            .formStyle(.grouped)

            if isRetranscoding {
                ProgressView("Re-encoding at new resolution…")
            }

            if let errorMessage {
                Text(errorMessage)
                    .foregroundStyle(.red)
                    .font(.caption)
            }

            HStack(spacing: 12) {
                Button(isActive ? "Update Wallpaper" : "Set as Wallpaper") {
                    setAsWallpaper()
                }
                .disabled(isApplying || isRetranscoding)

                if isActive {
                    Label("Active", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                }

                if item.kind == .image {
                    Text("Images can only be set on the desktop — lock screen sync requires video.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Button("Delete", role: .destructive) {
                    store.remove(item)
                    dismiss()
                }
            }
        }
        .padding(24)
        .frame(minWidth: 460)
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
        .onDisappear(perform: commitTitleAndCreator)
    }

    private var isActive: Bool {
        store.isActive(itemID: item.id)
    }

    @ViewBuilder
    private var preview: some View {
        switch item.kind {
        case .video:
            LoopingVideoPreview(url: item.transcodedFileURL)
        case .image:
            if let nsImage = NSImage(contentsOf: item.transcodedFileURL) {
                Image(nsImage: nsImage)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
            }
        }
    }

    private func setAsWallpaper() {
        isApplying = true
        errorMessage = nil
        Task {
            if case .failure(let error) = await WallpaperActivator.activate(item) {
                errorMessage = error.localizedDescription
            }
            isApplying = false
        }
    }

    private func commitTitleAndCreator() {
        var updated = store.items.first(where: { $0.id == item.id }) ?? item
        updated.title = title
        updated.creator = creator
        store.update(updated)
    }

    private func retranscode(to newResolution: TranscodeResolution) {
        isRetranscoding = true
        errorMessage = nil
        Task {
            do {
                try await ImportCoordinator.shared.retranscode(item: item, resolution: newResolution)
            } catch {
                errorMessage = error.localizedDescription
                resolution = item.resolution
            }
            isRetranscoding = false
        }
    }
}
