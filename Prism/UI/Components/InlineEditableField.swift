import SwiftUI

/// Shows `text` as plain, solid text with a small pencil button that swaps
/// in a TextField for editing. Commits on Enter or on tapping the checkmark.
struct InlineEditableField: View {
    let label: String
    @Binding var text: String
    var placeholder: String = ""
    var onCommit: () -> Void = {}

    @State private var isEditing = false
    @FocusState private var isFocused: Bool

    var body: some View {
        HStack(spacing: 6) {
            if isEditing {
                TextField(label, text: $text)
                    .labelsHidden()
                    .textFieldStyle(.roundedBorder)
                    .focused($isFocused)
                    .onSubmit(commit)

                Button(action: commit) {
                    Image(systemName: "checkmark.circle.fill")
                }
                .buttonStyle(.plain)
                .foregroundStyle(.green)
            } else {
                Text(text.isEmpty ? placeholder : text)
                    .foregroundStyle(text.isEmpty ? .secondary : .primary)

                Button {
                    isEditing = true
                    isFocused = true
                } label: {
                    Image(systemName: "pencil")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .onChange(of: isFocused) { _, focused in
            if !focused && isEditing {
                commit()
            }
        }
    }

    private func commit() {
        isEditing = false
        isFocused = false
        onCommit()
    }
}
