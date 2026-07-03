import Foundation

enum LibraryImportError: LocalizedError {
    case extractionFailed
    case malformedArchive

    var errorDescription: String? {
        switch self {
        case .extractionFailed: "Couldn't open the import archive."
        case .malformedArchive: "This doesn't look like a Prism export."
        }
    }
}

/// Extracts a Prism export .zip and merges its wallpapers/playlists into the
/// current library. Every imported item gets a fresh UUID and its media
/// files are copied under that new id, so there's no collision with
/// anything already in the library. Playlists are remapped to match.
@MainActor
enum LibraryImporter {
    static func importLibrary(from zipURL: URL) throws {
        let fm = FileManager.default
        let extractDir = fm.temporaryDirectory.appendingPathComponent("PrismImport-\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: extractDir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: extractDir) }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
        process.arguments = ["-x", "-k", zipURL.path, extractDir.path]
        try process.run()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { throw LibraryImportError.extractionFailed }

        guard let contentRoot = findContentRoot(in: extractDir) else {
            throw LibraryImportError.malformedArchive
        }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        let itemsData = try Data(contentsOf: contentRoot.appendingPathComponent("library.json"))
        let importedItems = try decoder.decode([WallpaperItem].self, from: itemsData)

        let playlistsURL = contentRoot.appendingPathComponent("playlists.json")
        let importedPlaylists: [Playlist] = (try? Data(contentsOf: playlistsURL)).flatMap {
            try? decoder.decode([Playlist].self, from: $0)
        } ?? []

        var idRemap: [UUID: UUID] = [:]

        for oldItem in importedItems {
            let newID = UUID()
            idRemap[oldItem.id] = newID

            let mediaExtension = oldItem.transcodedFileURL.pathExtension
            let newTranscodedURL = ApplicationSupportPaths.libraryDirectory.appendingPathComponent("\(newID.uuidString).\(mediaExtension)")
            let newThumbnailURL = ApplicationSupportPaths.thumbnailsDirectory.appendingPathComponent("\(newID.uuidString).png")

            let sourceMediaURL = contentRoot.appendingPathComponent("Library").appendingPathComponent(oldItem.transcodedFileURL.lastPathComponent)
            let sourceThumbURL = contentRoot.appendingPathComponent("Thumbnails").appendingPathComponent(oldItem.thumbnailFileURL.lastPathComponent)
            try? fm.copyItem(at: sourceMediaURL, to: newTranscodedURL)
            try? fm.copyItem(at: sourceThumbURL, to: newThumbnailURL)

            let newItem = WallpaperItem(
                id: newID,
                title: oldItem.title,
                creator: oldItem.creator,
                kind: oldItem.kind,
                sourceFileName: oldItem.sourceFileName,
                // Points at a path on the exporting machine — won't exist here.
                // Resolution editing will fail gracefully (RetranscodeError)
                // rather than crash; everything else works normally.
                originalSourceURL: oldItem.originalSourceURL,
                resolution: oldItem.resolution,
                transcodedFileURL: newTranscodedURL,
                thumbnailFileURL: newThumbnailURL,
                importedAt: oldItem.importedAt,
                metadata: oldItem.metadata,
                isSyncedToLockScreen: false,
                lockScreenAssetID: nil
            )
            LibraryStore.shared.add(newItem)
        }

        for oldPlaylist in importedPlaylists {
            let remappedItemIDs = oldPlaylist.itemIDs.compactMap { idRemap[$0] }
            guard !remappedItemIDs.isEmpty else { continue }

            var newPlaylist = LibraryStore.shared.createPlaylist(name: oldPlaylist.name)
            newPlaylist.itemIDs = remappedItemIDs
            newPlaylist.trigger = oldPlaylist.trigger
            newPlaylist.isShuffled = oldPlaylist.isShuffled
            newPlaylist.isEnabled = false
            LibraryStore.shared.updatePlaylist(newPlaylist)
        }
    }

    /// `ditto --keepParent` nests contents one directory level down, named
    /// after the original staging folder — find wherever library.json
    /// actually landed rather than assuming a fixed depth.
    private static func findContentRoot(in dir: URL) -> URL? {
        let fm = FileManager.default
        if fm.fileExists(atPath: dir.appendingPathComponent("library.json").path) {
            return dir
        }
        guard let contents = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.isDirectoryKey]) else {
            return nil
        }
        for entry in contents {
            let isDirectory = (try? entry.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory ?? false
            if isDirectory, fm.fileExists(atPath: entry.appendingPathComponent("library.json").path) {
                return entry
            }
        }
        return nil
    }
}
