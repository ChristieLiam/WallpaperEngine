import Foundation

/// This app's stable category/subcategory IDs in the Aerial manifest,
/// analogous to Backdrop's "BD000000-..." and Wallux's "WP000000-..." IDs
/// found on-device. v1 only ever syncs one active wallpaper at a time, so
/// there's exactly one category with exactly one asset in it.
private enum PrismCategoryID {
    static let category = "WE000000-0000-4000-8000-000000000001"
    static let subcategory = "WE000000-0000-4000-8000-000000000002"
}

enum AerialEntriesPatchError: LocalizedError {
    case malformedEntries

    var errorDescription: String? {
        "entries.json wasn't in the expected format."
    }
}

/// Reads/writes the Aerial picker's manifest (entries.json), matching the
/// exact schema confirmed on-device from Backdrop's and Wallux's own
/// real, working entries (categories[].subcategories[], assets[]).
struct AerialEntriesPatcher {
    private let locator: AerialStoreLocator

    init(locator: AerialStoreLocator) {
        self.locator = locator
    }

    /// Replaces this app's single category+asset entry with one pointing at
    /// the given asset. Any prior "Prism" entries are removed
    /// first, since v1 only supports one synced wallpaper at a time.
    func upsertAsset(assetID: UUID, title: String, videoFileURL: URL, thumbnailFileURL: URL) throws {
        let data = try Data(contentsOf: locator.entriesJSONURL)
        guard var root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw AerialEntriesPatchError.malformedEntries
        }

        var categories = (root["categories"] as? [[String: Any]]) ?? []
        var assets = (root["assets"] as? [[String: Any]]) ?? []

        categories.removeAll { ($0["id"] as? String) == PrismCategoryID.category }
        assets.removeAll { asset in
            guard let assetCategories = asset["categories"] as? [String] else { return false }
            return assetCategories.contains(PrismCategoryID.category)
        }

        let assetIDString = assetID.uuidString
        let previewImagePath = thumbnailFileURL.absoluteString

        categories.append([
            "id": PrismCategoryID.category,
            "localizedNameKey": "Prism",
            "localizedDescriptionKey": "Use Prism to change custom wallpapers",
            "previewImage": previewImagePath,
            "preferredOrder": 0,
            "representativeAssetID": assetIDString,
            "subcategories": [
                [
                    "id": PrismCategoryID.subcategory,
                    "localizedNameKey": "Prism",
                    "localizedDescriptionKey": "Use Prism to change custom wallpapers",
                    "previewImage": previewImagePath,
                    "preferredOrder": 0,
                    "representativeAssetID": assetIDString,
                ],
            ],
        ])

        let underscoredID = assetIDString.replacingOccurrences(of: "-", with: "_")
        assets.append([
            "id": assetIDString,
            "shotID": "CUSTOM_\(underscoredID)",
            "accessibilityLabel": title,
            "localizedNameKey": title,
            "includeInShuffle": true,
            "showInTopLevel": true,
            "url-4K-SDR-240FPS": videoFileURL.absoluteString,
            "previewImage": previewImagePath,
            "categories": [PrismCategoryID.category],
            "subcategories": [PrismCategoryID.subcategory],
            "pointsOfInterest": ["0": "CUSTOM_\(underscoredID)_0"],
            "preferredOrder": 0,
        ])

        root["categories"] = categories
        root["assets"] = assets

        let outData = try JSONSerialization.data(withJSONObject: root)
        try outData.write(to: locator.entriesJSONURL, options: .atomic)
    }

    /// Removes this app's category and asset entries entirely, used by
    /// "Restore Default Lock Screen".
    func removeOurEntries() throws {
        let data = try Data(contentsOf: locator.entriesJSONURL)
        guard var root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw AerialEntriesPatchError.malformedEntries
        }

        var categories = (root["categories"] as? [[String: Any]]) ?? []
        var assets = (root["assets"] as? [[String: Any]]) ?? []

        categories.removeAll { ($0["id"] as? String) == PrismCategoryID.category }
        assets.removeAll { asset in
            guard let assetCategories = asset["categories"] as? [String] else { return false }
            return assetCategories.contains(PrismCategoryID.category)
        }

        root["categories"] = categories
        root["assets"] = assets

        let outData = try JSONSerialization.data(withJSONObject: root)
        try outData.write(to: locator.entriesJSONURL, options: .atomic)
    }
}
