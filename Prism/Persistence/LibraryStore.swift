import Foundation
import Observation
import SwiftUI

@MainActor
@Observable
final class LibraryStore {
    static let shared = LibraryStore()

    private(set) var items: [WallpaperItem] = []
    private(set) var displayAssignments: [DisplayAssignment] = []
    private(set) var playlists: [Playlist] = []

    private init() {
        items = Self.readJSON(from: ApplicationSupportPaths.libraryCatalogFile) ?? []
        displayAssignments = Self.readJSON(from: ApplicationSupportPaths.displayAssignmentsFile) ?? []
        playlists = Self.readJSON(from: ApplicationSupportPaths.playlistsFile) ?? []
    }

    func add(_ item: WallpaperItem) {
        items.append(item)
        saveLibrary()
    }

    func remove(_ item: WallpaperItem) {
        items.removeAll { $0.id == item.id }
        displayAssignments.removeAll { $0.wallpaperItemID == item.id }
        for index in playlists.indices {
            playlists[index].itemIDs.removeAll { $0 == item.id }
        }
        saveLibrary()
        saveDisplayAssignments()
        savePlaylists()
    }

    func update(_ item: WallpaperItem) {
        guard let index = items.firstIndex(where: { $0.id == item.id }) else { return }
        items[index] = item
        saveLibrary()
    }

    /// "Active" means this item is the current wallpaper on at least one
    /// display, or synced to the lock screen — covers images too, since
    /// they can only ever be a desktop wallpaper. Always reads live state
    /// rather than a possibly-stale captured `WallpaperItem`, so this stays
    /// correct immediately after any activation.
    func isActive(itemID: UUID) -> Bool {
        guard let item = items.first(where: { $0.id == itemID }) else { return false }
        return item.isSyncedToLockScreen || displayAssignments.contains(where: { $0.wallpaperItemID == itemID })
    }

    func setAssignment(_ assignment: DisplayAssignment) {
        displayAssignments.removeAll { $0.displayID == assignment.displayID }
        displayAssignments.append(assignment)
        saveDisplayAssignments()
    }

    @discardableResult
    func createPlaylist(name: String) -> Playlist {
        let playlist = Playlist(name: name)
        playlists.append(playlist)
        savePlaylists()
        return playlist
    }

    func updatePlaylist(_ newValue: Playlist) {
        guard let index = playlists.firstIndex(where: { $0.id == newValue.id }) else { return }
        playlists[index] = newValue
        savePlaylists()
    }

    func deletePlaylist(_ playlistID: UUID) {
        playlists.removeAll { $0.id == playlistID }
        savePlaylists()
    }

    /// Manually picking a specific wallpaper overrides any running playlist.
    func disableAllPlaylists() {
        guard playlists.contains(where: { $0.isEnabled }) else { return }
        for index in playlists.indices {
            playlists[index].isEnabled = false
        }
        savePlaylists()
    }

    /// Only one playlist can drive the wallpaper at a time, so enabling one
    /// disables any other.
    func setPlaylistEnabled(_ playlistID: UUID, enabled: Bool) {
        for index in playlists.indices {
            if playlists[index].id == playlistID {
                playlists[index].isEnabled = enabled
            } else if enabled {
                playlists[index].isEnabled = false
            }
        }
        savePlaylists()
    }

    func addToPlaylist(playlistID: UUID, itemID: UUID) {
        guard let index = playlists.firstIndex(where: { $0.id == playlistID }),
              !playlists[index].itemIDs.contains(itemID) else { return }
        playlists[index].itemIDs.append(itemID)
        savePlaylists()
    }

    func removeFromPlaylist(playlistID: UUID, itemID: UUID) {
        guard let index = playlists.firstIndex(where: { $0.id == playlistID }) else { return }
        playlists[index].itemIDs.removeAll { $0 == itemID }
        savePlaylists()
    }

    func movePlaylistItems(playlistID: UUID, fromOffsets source: IndexSet, toOffset destination: Int) {
        guard let index = playlists.firstIndex(where: { $0.id == playlistID }) else { return }
        playlists[index].itemIDs.move(fromOffsets: source, toOffset: destination)
        savePlaylists()
    }

    private func saveLibrary() {
        Self.writeJSON(items, to: ApplicationSupportPaths.libraryCatalogFile)
    }

    private func saveDisplayAssignments() {
        Self.writeJSON(displayAssignments, to: ApplicationSupportPaths.displayAssignmentsFile)
    }

    private func savePlaylists() {
        Self.writeJSON(playlists, to: ApplicationSupportPaths.playlistsFile)
    }

    private static func readJSON<T: Decodable>(from url: URL) -> T? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(T.self, from: data)
    }

    /// `.atomic` makes Data.write itself write-to-temp-then-rename, so no manual
    /// temp file dance is needed to avoid partial reads.
    private static func writeJSON<T: Encodable>(_ value: T, to url: URL) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(value) else { return }
        try? data.write(to: url, options: .atomic)
    }
}
