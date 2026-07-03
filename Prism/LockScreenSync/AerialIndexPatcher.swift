import Foundation

enum AerialIndexPatchError: LocalizedError {
    case malformedIndex

    var errorDescription: String? {
        "Index.plist wasn't in the expected format."
    }
}

/// Reads/writes Index.plist's wallpaper-choice nodes. The outer document
/// shape is Apple-internal and irregular, so it's handled as an untyped
/// PropertyListSerialization graph rather than forced through Codable —
/// only the specific nested `Configuration` blobs this app cares about are
/// touched, everything else is passed through unmodified.
///
/// Confirmed on-device (Milestone 0): a single "Linked" node per
/// Display/Space/SystemDefault governs desktop, lock screen, and screensaver
/// together — there's no separate lock-screen-only key. Writing the same
/// `{"assetID": "<uuid>"}` blob into every existing Linked node covers every
/// surface regardless of the user's per-display/per-space wallpaper settings.
struct AerialIndexPatcher {
    private let locator: AerialStoreLocator

    init(locator: AerialStoreLocator) {
        self.locator = locator
    }

    func applyAssetID(_ assetID: UUID) throws {
        let data = try Data(contentsOf: locator.indexPlistURL)
        guard var root = try PropertyListSerialization.propertyList(
            from: data,
            options: [.mutableContainersAndLeaves],
            format: nil
        ) as? [String: Any] else {
            throw AerialIndexPatchError.malformedIndex
        }

        let now = Date()
        let configuration = try makeConfigurationBlob(assetID: assetID)

        // SystemDefault always exists and is the node verified working end to end.
        root["SystemDefault"] = makeLinkedNode(configuration: configuration, now: now)

        // Update any existing per-display nodes (don't synthesize new ones —
        // macOS creates these itself once a display/space has been touched).
        if var displays = root["Displays"] as? [String: Any] {
            for key in displays.keys {
                displays[key] = makeLinkedNode(configuration: configuration, now: now)
            }
            root["Displays"] = displays
        }

        if var spaces = root["Spaces"] as? [String: Any] {
            for (spaceKey, spaceValueAny) in spaces {
                guard var spaceValue = spaceValueAny as? [String: Any] else { continue }
                spaceValue["Default"] = makeLinkedNode(configuration: configuration, now: now)
                if var spaceDisplays = spaceValue["Displays"] as? [String: Any] {
                    for displayKey in spaceDisplays.keys {
                        spaceDisplays[displayKey] = makeLinkedNode(configuration: configuration, now: now)
                    }
                    spaceValue["Displays"] = spaceDisplays
                }
                spaces[spaceKey] = spaceValue
            }
            root["Spaces"] = spaces
        }

        let outData = try PropertyListSerialization.data(fromPropertyList: root, format: .binary, options: 0)
        try outData.write(to: locator.indexPlistURL, options: .atomic)
    }

    private func makeConfigurationBlob(assetID: UUID) throws -> Data {
        try PropertyListSerialization.data(
            fromPropertyList: ["assetID": assetID.uuidString],
            format: .binary,
            options: 0
        )
    }

    private func makeLinkedNode(configuration: Data, now: Date) -> [String: Any] {
        [
            "Type": "linked",
            "Linked": [
                "Content": [
                    "Choices": [
                        [
                            "Configuration": configuration,
                            "Files": [],
                            "Provider": "com.apple.wallpaper.choice.aerials",
                        ] as [String: Any],
                    ],
                    "EncodedOptionValues": "$null",
                    "Shuffle": "$null",
                ] as [String: Any],
                "LastSet": now,
                "LastUse": now,
            ] as [String: Any],
        ]
    }
}
