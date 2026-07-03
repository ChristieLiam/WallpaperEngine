import Foundation

struct DisplayAssignment: Codable, Hashable {
    var displayID: String
    var wallpaperItemID: UUID
    var appliesToAllSpaces: Bool
}
