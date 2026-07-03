import SwiftUI
import AVFoundation

/// Wraps the same AVPlayerLayer-backed view used for the actual desktop
/// wallpaper, rather than AVKit's `VideoPlayer` — which crashes here with a
/// Swift metadata-resolution fatal error inside NSViewRepresentable's
/// _makeView (reproducible via the crash reporter, not something in our own
/// code to fix). Sidestepping AVKit entirely avoids that surface, and this
/// path is already proven working as the desktop renderer.
struct LoopingVideoPreview: NSViewRepresentable {
    let url: URL

    func makeNSView(context: Context) -> DesktopPlayerView {
        let player = AVQueuePlayer()
        let item = AVPlayerItem(url: url)
        context.coordinator.looper = AVPlayerLooper(player: player, templateItem: item)
        let view = DesktopPlayerView(player: player)
        player.play()
        return view
    }

    func updateNSView(_ nsView: DesktopPlayerView, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator() }

    final class Coordinator {
        var looper: AVPlayerLooper?
    }
}
