import Foundation

/// What advances a playlist to its next item.
enum PlaylistTrigger: Codable, Hashable {
    case interval(seconds: TimeInterval)
    case displayWake
}

/// One named, ordered rotation of Library items. Only one playlist can be
/// enabled at a time (enabling one disables any other) since there's only
/// one active desktop/lock screen wallpaper to rotate.
struct Playlist: Codable, Identifiable, Hashable {
    let id: UUID
    var name: String
    var itemIDs: [UUID] = []
    var trigger: PlaylistTrigger = .interval(seconds: PlaylistInterval.thirtyMinutes.rawValue)
    var isEnabled: Bool = false
    var isShuffled: Bool = false

    init(id: UUID = UUID(), name: String) {
        self.id = id
        self.name = name
    }
}

/// Common rotation steps from 5 minutes to 6 hours.
enum PlaylistInterval: TimeInterval, CaseIterable, Identifiable {
    case fiveMinutes = 300
    case tenMinutes = 600
    case fifteenMinutes = 900
    case thirtyMinutes = 1800
    case oneHour = 3600
    case twoHours = 7200
    case threeHours = 10800
    case fourHours = 14400
    case sixHours = 21600

    var id: TimeInterval { rawValue }

    var label: String {
        switch self {
        case .fiveMinutes: "5 minutes"
        case .tenMinutes: "10 minutes"
        case .fifteenMinutes: "15 minutes"
        case .thirtyMinutes: "30 minutes"
        case .oneHour: "1 hour"
        case .twoHours: "2 hours"
        case .threeHours: "3 hours"
        case .fourHours: "4 hours"
        case .sixHours: "6 hours"
        }
    }
}
