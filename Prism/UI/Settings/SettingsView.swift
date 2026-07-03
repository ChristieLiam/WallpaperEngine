import SwiftUI
import ServiceManagement
import UniformTypeIdentifiers

struct SettingsView: View {
    @State private var launchAtLoginEnabled = SMAppService.mainApp.status == .enabled
    @State private var isRestoring = false
    @State private var restoreMessage: String?
    @State private var backupMessage: String?
    @State private var validationResult: Result<Void, LockScreenSyncError>?

    var body: some View {
        Form {
            Section("General") {
                Toggle("Launch at Login", isOn: $launchAtLoginEnabled)
                    .onChange(of: launchAtLoginEnabled) { _, newValue in
                        toggleLaunchAtLogin(newValue)
                    }
            }

            Section {
                DisplayAssignmentView()
            } header: {
                Text("Per-Display Wallpaper")
            } footer: {
                Text("\"Set as Wallpaper\" in the Library normally applies to every display at once. Use these pickers instead if you have multiple monitors and want a different wallpaper on each one.")
            }

            Section {
                lockScreenStatusRow

                Button("Turn Off Lock Screen Sync", role: .destructive) {
                    turnOffLockScreenSync()
                }
                .disabled(isRestoring)

                Button("Open Library Folder in Finder") {
                    NSWorkspace.shared.open(ApplicationSupportPaths.root)
                }

                if let restoreMessage {
                    Text(restoreMessage)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } header: {
                Text("Advanced")
            } footer: {
                Text("Your normal wallpaper already shows up automatically whenever Prism isn't running — you don't need this for everyday quitting. Use it only if you want Prism to stop managing your lock screen entirely, even while it's open.")
            }

            Section {
                Button("Export Library…") {
                    exportLibrary()
                }
                Button("Import Library…") {
                    importLibrary()
                }
                if let backupMessage {
                    Text(backupMessage)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } header: {
                Text("Backup")
            } footer: {
                Text("Export saves your wallpapers, playlists, and settings to a single file you can restore from later or move to another Mac.")
            }

            AboutSectionView()
        }
        .formStyle(.grouped)
        .navigationTitle("Settings")
        .task {
            validationResult = LockScreenSyncCoordinator.shared.validateEnvironment()
        }
    }

    @ViewBuilder
    private var lockScreenStatusRow: some View {
        switch validationResult {
        case .success:
            Label("Lock screen sync is available", systemImage: "checkmark.circle.fill")
                .foregroundStyle(.green)
        case .failure(let error):
            Label(error.localizedDescription, systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
        case nil:
            Text("Checking…")
                .foregroundStyle(.secondary)
        }
    }

    private func toggleLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            launchAtLoginEnabled = SMAppService.mainApp.status == .enabled
        }
    }

    private func exportLibrary() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "Prism Library.zip"
        panel.allowedContentTypes = [.zip]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try LibraryExporter.export(to: url)
            backupMessage = "Exported to \(url.lastPathComponent)."
        } catch {
            backupMessage = "Export failed: \(error.localizedDescription)"
        }
    }

    private func importLibrary() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.zip]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try LibraryImporter.importLibrary(from: url)
            backupMessage = "Imported wallpapers and playlists from \(url.lastPathComponent)."
        } catch {
            backupMessage = "Import failed: \(error.localizedDescription)"
        }
    }

    private func turnOffLockScreenSync() {
        isRestoring = true
        restoreMessage = nil
        Task {
            do {
                try LockScreenSyncCoordinator.shared.turnOffLockScreenSync()
                restoreMessage = "Lock screen sync turned off — restored your original wallpaper."
            } catch {
                restoreMessage = "Failed: \(error.localizedDescription)"
            }
            isRestoring = false
        }
    }
}

#Preview {
    SettingsView()
}
