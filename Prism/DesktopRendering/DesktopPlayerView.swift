import AppKit
import AVFoundation

/// A layer-backed NSView whose backing layer is an AVPlayerLayer, so video
/// content renders directly without an intermediate NSView drawing pass.
final class DesktopPlayerView: NSView {
    private let player: AVQueuePlayer

    init(player: AVQueuePlayer) {
        self.player = player
        super.init(frame: .zero)
        wantsLayer = true
        autoresizingMask = [.width, .height]
        (layer as? AVPlayerLayer)?.player = player
        (layer as? AVPlayerLayer)?.videoGravity = .resizeAspectFill
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func makeBackingLayer() -> CALayer {
        AVPlayerLayer()
    }
}
