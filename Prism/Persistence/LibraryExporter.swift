import Foundation

enum LibraryExportError: LocalizedError {
    case zipFailed

    var errorDescription: String? {
        "Couldn't create the export archive."
    }
}

/// Packages library.json, playlists.json, and the media/thumbnail files into
/// a single .zip using the system `ditto` tool (no extra dependencies).
enum LibraryExporter {
    static func export(to destinationZipURL: URL) throws {
        let fm = FileManager.default
        let stagingDir = fm.temporaryDirectory.appendingPathComponent("PrismExport-\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: stagingDir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: stagingDir) }

        try copyOrWriteEmptyArray(from: ApplicationSupportPaths.libraryCatalogFile, to: stagingDir.appendingPathComponent("library.json"))
        try copyOrWriteEmptyArray(from: ApplicationSupportPaths.playlistsFile, to: stagingDir.appendingPathComponent("playlists.json"))

        if fm.fileExists(atPath: ApplicationSupportPaths.libraryDirectory.path) {
            try fm.copyItem(at: ApplicationSupportPaths.libraryDirectory, to: stagingDir.appendingPathComponent("Library"))
        }
        if fm.fileExists(atPath: ApplicationSupportPaths.thumbnailsDirectory.path) {
            try fm.copyItem(at: ApplicationSupportPaths.thumbnailsDirectory, to: stagingDir.appendingPathComponent("Thumbnails"))
        }

        if fm.fileExists(atPath: destinationZipURL.path) {
            try fm.removeItem(at: destinationZipURL)
        }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
        process.arguments = ["-c", "-k", "--keepParent", stagingDir.path, destinationZipURL.path]
        try process.run()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { throw LibraryExportError.zipFailed }
    }

    private static func copyOrWriteEmptyArray(from source: URL, to destination: URL) throws {
        if FileManager.default.fileExists(atPath: source.path) {
            try FileManager.default.copyItem(at: source, to: destination)
        } else {
            try Data("[]".utf8).write(to: destination)
        }
    }
}
