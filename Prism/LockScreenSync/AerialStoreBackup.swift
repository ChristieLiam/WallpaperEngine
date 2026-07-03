import Foundation

/// Backs up Apple's Index.plist/Index_v2.plist the first time Prism ever
/// runs, before anything could touch them — this captures whatever the
/// user's wallpaper was before Prism existed (stock, or some other app's),
/// and is the permanent baseline every future "turn off lock screen sync"
/// and quit-time revert restores back to.
struct AerialStoreBackup {
    private let locator: AerialStoreLocator
    private let backupDirectory: URL

    init(locator: AerialStoreLocator) {
        self.locator = locator
        self.backupDirectory = ApplicationSupportPaths.root.appendingPathComponent("WallpaperStoreBackup", isDirectory: true)
    }

    var indexBackupURL: URL { backupDirectory.appendingPathComponent("Index.original.plist") }
    var indexV2BackupURL: URL { backupDirectory.appendingPathComponent("Index_v2.original.plist") }
    var entriesBackupURL: URL { backupDirectory.appendingPathComponent("entries.original.json") }

    var hasBackup: Bool {
        FileManager.default.fileExists(atPath: indexBackupURL.path)
    }

    /// No-ops if a backup already exists — this must only ever capture the
    /// state from before this app touched anything.
    func backupIfNeeded() throws {
        guard !hasBackup else { return }

        try FileManager.default.createDirectory(at: backupDirectory, withIntermediateDirectories: true)

        try FileManager.default.copyItem(at: locator.indexPlistURL, to: indexBackupURL)
        if FileManager.default.fileExists(atPath: locator.indexV2PlistURL.path) {
            try FileManager.default.copyItem(at: locator.indexV2PlistURL, to: indexV2BackupURL)
        }
        try FileManager.default.copyItem(at: locator.entriesJSONURL, to: entriesBackupURL)
    }

    /// Restores Apple's original files from backup. The backup itself is
    /// left in place (not consumed) — this needs to be reusable every time
    /// Prism quits, not just once, so the very first snapshot ever taken
    /// stays the permanent baseline until the user explicitly turns lock
    /// screen sync off for good.
    func restore() throws {
        guard hasBackup else { return }

        try restoreLiveFile(at: locator.indexPlistURL, fromCopyOf: indexBackupURL)
        if FileManager.default.fileExists(atPath: indexV2BackupURL.path) {
            try restoreLiveFile(at: locator.indexV2PlistURL, fromCopyOf: indexV2BackupURL)
        }
        try restoreLiveFile(at: locator.entriesJSONURL, fromCopyOf: entriesBackupURL)
    }

    /// `replaceItemAt` moves (consumes) its source, so a copy is made into a
    /// throwaway temp file first — that's what gets consumed, leaving the
    /// real backup file untouched for next time.
    private func restoreLiveFile(at liveURL: URL, fromCopyOf backupURL: URL) throws {
        let tempURL = liveURL.deletingLastPathComponent()
            .appendingPathComponent(".\(liveURL.lastPathComponent).restore-\(UUID().uuidString)")
        try FileManager.default.copyItem(at: backupURL, to: tempURL)
        _ = try FileManager.default.replaceItemAt(liveURL, withItemAt: tempURL)
    }
}
