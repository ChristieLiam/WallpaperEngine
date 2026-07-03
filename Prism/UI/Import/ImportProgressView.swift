import SwiftUI

struct ImportProgressView: View {
    let tasks: [ImportTask]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(tasks) { task in
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(task.fileName)
                            .lineLimit(1)
                        Spacer()
                        statusLabel(for: task.state)
                            .font(.caption)
                    }
                    if task.state == .inProgress {
                        ProgressView(value: task.progress)
                    }
                }
            }
        }
        .padding(16)
        .glassEffect(.regular, in: .rect(cornerRadius: 12))
    }

    @ViewBuilder
    private func statusLabel(for state: ImportTask.State) -> some View {
        switch state {
        case .inProgress:
            Text("Importing…")
                .foregroundStyle(.secondary)
        case .completed:
            Label("Done", systemImage: "checkmark.circle.fill")
                .foregroundStyle(.green)
        case .failed(let message):
            Label(message, systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(.red)
        }
    }
}
