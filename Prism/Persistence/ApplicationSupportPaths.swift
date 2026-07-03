import Foundation

/// Resolves this app's own storage under Application Support.
/// Not to be confused with the system's Aerial wallpaper store used by LockScreenSync.
enum ApplicationSupportPaths {
    static let root: URL = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let bundleID = Bundle.main.bundleIdentifier ?? "com.liamchristie.prism"
        let url = base.appendingPathComponent(bundleID, isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }()

    static let libraryDirectory: URL = {
        let url = root.appendingPathComponent("Library", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }()

    static let thumbnailsDirectory: URL = {
        let url = root.appendingPathComponent("Thumbnails", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }()

    static var libraryCatalogFile: URL {
        root.appendingPathComponent("library.json")
    }

    static var displayAssignmentsFile: URL {
        root.appendingPathComponent("displayAssignments.json")
    }

    static var playlistsFile: URL {
        root.appendingPathComponent("playlists.json")
    }
}
