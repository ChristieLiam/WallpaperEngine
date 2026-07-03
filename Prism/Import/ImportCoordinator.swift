import AVFoundation
import AppKit

@MainActor
final class ImportCoordinator {
    static let shared = ImportCoordinator()

    private init() {}

    func importFile(
        at sourceURL: URL,
        title: String? = nil,
        creator: String = "",
        resolution: TranscodeResolution = .original,
        progress: @escaping @Sendable (Double) -> Void = { _ in }
    ) async throws {
        let kind = try await ImportValidator.validate(fileAt: sourceURL)
        let id = UUID()
        let thumbnailURL = ApplicationSupportPaths.thumbnailsDirectory.appendingPathComponent("\(id.uuidString).png")

        let transcodedURL: URL
        let metadata: ImportMetadata

        switch kind {
        case .video:
            (transcodedURL, metadata) = try await importVideo(
                id: id,
                sourceURL: sourceURL,
                resolution: resolution,
                progress: progress
            )
        case .image:
            (transcodedURL, metadata) = try importImage(id: id, sourceURL: sourceURL)
            progress(1.0)
        }

        try await ThumbnailGenerator.generateThumbnail(
            for: kind,
            sourceURL: transcodedURL,
            destinationURL: thumbnailURL
        )

        let item = WallpaperItem(
            id: id,
            title: title?.isEmpty == false ? title! : sourceURL.deletingPathExtension().lastPathComponent,
            creator: creator,
            kind: kind,
            sourceFileName: sourceURL.lastPathComponent,
            originalSourceURL: sourceURL,
            resolution: kind == .video ? resolution : .original,
            transcodedFileURL: transcodedURL,
            thumbnailFileURL: thumbnailURL,
            importedAt: Date(),
            metadata: metadata,
            isSyncedToLockScreen: false,
            lockScreenAssetID: nil
        )

        LibraryStore.shared.add(item)
    }

    /// Re-transcodes an existing item's video at a new target resolution,
    /// from the retained original source file, and updates it in place
    /// (same id, same file paths — just new content/metadata).
    func retranscode(
        item: WallpaperItem,
        resolution: TranscodeResolution,
        progress: @escaping @Sendable (Double) -> Void = { _ in }
    ) async throws {
        guard item.kind == .video else { return }
        guard FileManager.default.fileExists(atPath: item.originalSourceURL.path) else {
            throw RetranscodeError.originalSourceMissing
        }

        let (transcodedURL, metadata) = try await importVideo(
            id: item.id,
            sourceURL: item.originalSourceURL,
            resolution: resolution,
            progress: progress
        )

        try await ThumbnailGenerator.generateThumbnail(
            for: .video,
            sourceURL: transcodedURL,
            destinationURL: item.thumbnailFileURL
        )
        ThumbnailImageCache.shared.invalidate(item.thumbnailFileURL)

        var updated = item
        updated.metadata = metadata
        updated.resolution = resolution
        LibraryStore.shared.update(updated)
    }

    private func importVideo(
        id: UUID,
        sourceURL: URL,
        resolution: TranscodeResolution,
        progress: @escaping @Sendable (Double) -> Void
    ) async throws -> (URL, ImportMetadata) {
        let asset = AVURLAsset(url: sourceURL)
        let duration = try await asset.load(.duration)
        let tracks = try await asset.loadTracks(withMediaType: .video)
        let originalCodec: String? = if let track = tracks.first {
            try await track.load(.formatDescriptions).first.map { fourCCString(CMFormatDescriptionGetMediaSubType($0)) }
        } else {
            nil
        }
        let size = try await tracks.first?.load(.naturalSize) ?? .zero

        let transcodedURL = ApplicationSupportPaths.libraryDirectory.appendingPathComponent("\(id.uuidString).mov")
        try await VideoTranscoder().transcode(
            sourceURL: sourceURL,
            to: transcodedURL,
            resolution: resolution,
            progress: progress
        )

        let outputSize = try await AVURLAsset(url: transcodedURL).loadTracks(withMediaType: .video).first?.load(.naturalSize) ?? size
        let fileSize = fileSizeBytes(at: transcodedURL)
        let metadata = ImportMetadata(
            durationSeconds: duration.seconds,
            pixelWidth: Int(outputSize.width),
            pixelHeight: Int(outputSize.height),
            originalCodec: originalCodec,
            transcodedCodec: "hevc",
            fileSizeBytes: fileSize,
            transcodeCompletedAt: Date()
        )
        return (transcodedURL, metadata)
    }

    private func importImage(id: UUID, sourceURL: URL) throws -> (URL, ImportMetadata) {
        let ext = sourceURL.pathExtension.lowercased()
        let transcodedURL = ApplicationSupportPaths.libraryDirectory.appendingPathComponent("\(id.uuidString).\(ext)")
        try FileManager.default.copyItem(at: sourceURL, to: transcodedURL)

        let size = NSImage(contentsOf: sourceURL)?.size ?? .zero
        let fileSize = fileSizeBytes(at: transcodedURL)
        let metadata = ImportMetadata(
            durationSeconds: nil,
            pixelWidth: Int(size.width),
            pixelHeight: Int(size.height),
            originalCodec: ext,
            transcodedCodec: ext,
            fileSizeBytes: fileSize,
            transcodeCompletedAt: Date()
        )
        return (transcodedURL, metadata)
    }

    private func fileSizeBytes(at url: URL) -> Int64 {
        (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int64) ?? 0
    }
}

enum RetranscodeError: LocalizedError {
    case originalSourceMissing

    var errorDescription: String? {
        "The original file this was imported from can't be found anymore, so the resolution can't be changed."
    }
}
