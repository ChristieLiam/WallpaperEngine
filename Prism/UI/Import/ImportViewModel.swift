import Foundation

struct ImportTask: Identifiable, Equatable {
    enum State: Equatable {
        case inProgress
        case completed
        case failed(String)
    }

    let id = UUID()
    let fileName: String
    var progress: Double = 0
    var state: State = .inProgress
}

struct PendingImport: Identifiable {
    let id = UUID()
    let url: URL
}

@MainActor
@Observable
final class ImportViewModel {
    var tasks: [ImportTask] = []
    var pendingConfigQueue: [PendingImport] = []

    func enqueueFiles(at urls: [URL]) {
        pendingConfigQueue.append(contentsOf: urls.map(PendingImport.init))
    }

    func confirmPendingImport(_ pending: PendingImport, title: String, creator: String, resolution: TranscodeResolution) {
        pendingConfigQueue.removeAll { $0.id == pending.id }
        startImport(url: pending.url, title: title, creator: creator, resolution: resolution)
    }

    func skipPendingImport(_ pending: PendingImport) {
        pendingConfigQueue.removeAll { $0.id == pending.id }
    }

    private func startImport(url: URL, title: String, creator: String, resolution: TranscodeResolution) {
        let task = ImportTask(fileName: url.lastPathComponent)
        tasks.append(task)
        let id = task.id

        Task {
            do {
                try await ImportCoordinator.shared.importFile(
                    at: url,
                    title: title,
                    creator: creator,
                    resolution: resolution
                ) { progress in
                    Task { @MainActor in
                        self.updateProgress(id: id, progress: progress)
                    }
                }
                markCompleted(id: id)
            } catch {
                markFailed(id: id, message: error.localizedDescription)
            }
        }
    }

    private func updateProgress(id: UUID, progress: Double) {
        guard let index = tasks.firstIndex(where: { $0.id == id }) else { return }
        tasks[index].progress = progress
    }

    private func markCompleted(id: UUID) {
        guard let index = tasks.firstIndex(where: { $0.id == id }) else { return }
        tasks[index].state = .completed
        tasks[index].progress = 1.0
    }

    private func markFailed(id: UUID, message: String) {
        guard let index = tasks.firstIndex(where: { $0.id == id }) else { return }
        tasks[index].state = .failed(message)
    }
}
