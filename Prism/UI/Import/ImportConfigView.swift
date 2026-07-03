import SwiftUI

struct ImportConfigView: View {
    let pending: PendingImport
    var onConfirm: (_ title: String, _ creator: String, _ resolution: TranscodeResolution) -> Void
    var onCancel: () -> Void

    @State private var title: String
    @State private var creator = ""
    @State private var resolution: TranscodeResolution = .original

    init(
        pending: PendingImport,
        onConfirm: @escaping (String, String, TranscodeResolution) -> Void,
        onCancel: @escaping () -> Void
    ) {
        self.pending = pending
        self.onConfirm = onConfirm
        self.onCancel = onCancel
        _title = State(initialValue: pending.url.deletingPathExtension().lastPathComponent)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("New Wallpaper")
                .font(.title2)

            Form {
                TextField("Name", text: $title)
                TextField("Creator (optional)", text: $creator)
                Picker("Resolution", selection: $resolution) {
                    ForEach(TranscodeResolution.allCases) { option in
                        Text(option.label).tag(option)
                    }
                }
            }
            .formStyle(.grouped)

            HStack {
                Spacer()
                Button("Cancel") { onCancel() }
                Button("Import") { onConfirm(title, creator, resolution) }
                    .keyboardShortcut(.defaultAction)
                    .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding(24)
        .frame(minWidth: 380)
    }
}
