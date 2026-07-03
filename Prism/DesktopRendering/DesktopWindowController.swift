import AppKit
import AVFoundation

extension NSScreen {
    var displayID: CGDirectDisplayID {
        (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0
    }
}

/// Owns one borderless, desktop-level window per NSScreen, each looping its
/// own AVQueuePlayer. Window level is desktopIconLevel - 1, matching the
/// technique used by Plash/Backdrop/Wallux: below icons, above the desktop
/// picture layer, joined to all Spaces.
@MainActor
final class DesktopWindowController {
    static let shared = DesktopWindowController()

    private var windows: [CGDirectDisplayID: NSWindow] = [:]
    private var players: [CGDirectDisplayID: AVQueuePlayer] = [:]
    private var loopers: [CGDirectDisplayID: AVPlayerLooper] = [:]
    private(set) var currentFileURLs: [CGDirectDisplayID: URL] = [:]

    private init() {}

    var activeDisplayIDs: Set<CGDirectDisplayID> { Set(windows.keys) }

    func setWallpaper(fileURL: URL, on screen: NSScreen) {
        let displayID = screen.displayID
        tearDownWindow(for: displayID)

        let item = AVPlayerItem(url: fileURL)
        let player = AVQueuePlayer()
        let looper = AVPlayerLooper(player: player, templateItem: item)
        let playerView = DesktopPlayerView(player: player)
        playerView.frame = CGRect(origin: .zero, size: screen.frame.size)

        let window = NSWindow(
            contentRect: screen.frame,
            styleMask: .borderless,
            backing: .buffered,
            defer: false,
            screen: screen
        )
        window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) - 1)
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        window.ignoresMouseEvents = true
        window.isOpaque = true
        window.hasShadow = false
        window.backgroundColor = .black
        window.contentView = playerView
        window.setFrame(screen.frame, display: true)
        window.orderFrontRegardless()

        windows[displayID] = window
        players[displayID] = player
        loopers[displayID] = looper
        currentFileURLs[displayID] = fileURL

        player.play()
    }

    func tearDownWindow(for displayID: CGDirectDisplayID) {
        players[displayID]?.pause()
        windows[displayID]?.orderOut(nil)
        windows[displayID] = nil
        players[displayID] = nil
        loopers[displayID] = nil
        currentFileURLs[displayID] = nil
    }

    func tearDownAll() {
        for displayID in windows.keys {
            tearDownWindow(for: displayID)
        }
    }

    func pauseAll() {
        players.values.forEach { $0.pause() }
    }

    func resumeAll() {
        players.values.forEach { $0.play() }
    }
}
