import AVFoundation

enum VideoTranscodeError: LocalizedError {
    case exportSessionCreationFailed
    case exportProducedNoOutput

    var errorDescription: String? {
        switch self {
        case .exportSessionCreationFailed:
            "Couldn't start transcoding this video."
        case .exportProducedNoOutput:
            "Transcoding finished but produced no output file."
        }
    }
}

/// AVAssetExportSession isn't marked Sendable in the SDK, but Apple's own
/// `states(updateInterval:)` API is explicitly designed to be observed
/// concurrently while `export(to:as:)` runs on the same session — this box
/// just asserts that documented safety to the strict concurrency checker.
private final class UncheckedSendableBox<Wrapped>: @unchecked Sendable {
    let value: Wrapped
    init(_ value: Wrapped) { self.value = value }
}

/// Transcodes to HEVC .mov, matching the format macOS's own Aerial wallpaper
/// store uses (confirmed via on-device inspection: hvc1, SDR, no audio track
/// required — see Milestone 0 findings in the plan).
struct VideoTranscoder {
    func transcode(
        sourceURL: URL,
        to destinationURL: URL,
        resolution: TranscodeResolution = .original,
        progress: @escaping @Sendable (Double) -> Void = { _ in }
    ) async throws {
        if FileManager.default.fileExists(atPath: destinationURL.path) {
            try FileManager.default.removeItem(at: destinationURL)
        }

        let asset = AVURLAsset(url: sourceURL)
        guard let exportSession = AVAssetExportSession(
            asset: asset,
            presetName: AVAssetExportPresetHEVCHighestQuality
        ) else {
            throw VideoTranscodeError.exportSessionCreationFailed
        }
        exportSession.outputFileType = .mov

        if let maxLongEdge = resolution.maxLongEdge {
            exportSession.videoComposition = try await Self.makeVideoComposition(asset: asset, maxLongEdge: maxLongEdge)
        }

        let sessionBox = UncheckedSendableBox(exportSession)
        let progressTask = Task {
            for await state in sessionBox.value.states(updateInterval: 0.2) {
                if case .exporting(let progressValue) = state {
                    progress(progressValue.fractionCompleted)
                }
            }
        }
        defer { progressTask.cancel() }

        try await exportSession.export(to: destinationURL, as: .mov)

        guard FileManager.default.fileExists(atPath: destinationURL.path) else {
            throw VideoTranscodeError.exportProducedNoOutput
        }
        progress(1.0)
    }

    /// Builds a composition that scales down to fit within `maxLongEdge`
    /// while preserving aspect ratio (never upscales, never distorts).
    /// Accounts for the track's preferredTransform so rotated source video
    /// still comes out right-side-up.
    private static func makeVideoComposition(asset: AVAsset, maxLongEdge: CGFloat) async throws -> AVMutableVideoComposition? {
        guard let track = try await asset.loadTracks(withMediaType: .video).first else { return nil }

        let naturalSize = try await track.load(.naturalSize)
        let transform = try await track.load(.preferredTransform)
        let displayRect = CGRect(origin: .zero, size: naturalSize).applying(transform)
        let displaySize = CGSize(width: abs(displayRect.width), height: abs(displayRect.height))

        guard max(displaySize.width, displaySize.height) > maxLongEdge else {
            return nil
        }

        let scale = maxLongEdge / max(displaySize.width, displaySize.height)
        let renderSize = CGSize(
            width: (displaySize.width * scale).rounded(.down),
            height: (displaySize.height * scale).rounded(.down)
        )

        let composition = AVMutableVideoComposition()
        composition.renderSize = renderSize
        composition.frameDuration = CMTime(value: 1, timescale: 30)

        let instruction = AVMutableVideoCompositionInstruction()
        instruction.timeRange = CMTimeRange(start: .zero, duration: try await asset.load(.duration))

        let layerInstruction = AVMutableVideoCompositionLayerInstruction(assetTrack: track)
        let scaledTransform = transform.concatenating(CGAffineTransform(scaleX: scale, y: scale))
        layerInstruction.setTransform(scaledTransform, at: .zero)
        instruction.layerInstructions = [layerInstruction]
        composition.instructions = [instruction]

        return composition
    }
}
