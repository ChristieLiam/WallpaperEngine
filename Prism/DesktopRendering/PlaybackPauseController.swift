import AppKit
import Foundation

/// Aggregates every reason playback should pause into one flag. Precedence
/// doesn't matter in practice since these are OR'd together, but conceptually:
/// locked/asleep > fullscreen-cover > Low Power Mode > manual pause.
@MainActor
final class PlaybackPauseController {
    static let shared = PlaybackPauseController()

    private(set) var isRenderingAllowed = true {
        didSet {
            guard isRenderingAllowed != oldValue else { return }
            if isRenderingAllowed {
                DesktopWindowController.shared.resumeAll()
            } else {
                DesktopWindowController.shared.pauseAll()
            }
        }
    }

    private var isLockedOrAsleep = false
    private var isFullscreenCovered = false
    private var isLowPowerMode = false
    private var isManuallyPaused = false

    private var tokens: [NSObjectProtocol] = []
    private var fullscreenCheckTimer: Timer?

    private init() {}

    func start() {
        guard tokens.isEmpty else { return }

        let dnc = DistributedNotificationCenter.default()
        tokens.append(dnc.addObserver(forName: Notification.Name("com.apple.screenIsLocked"), object: nil, queue: .main) { [weak self] _ in
            self?.isLockedOrAsleep = true
            self?.recompute()
        })
        tokens.append(dnc.addObserver(forName: Notification.Name("com.apple.screenIsUnlocked"), object: nil, queue: .main) { [weak self] _ in
            self?.isLockedOrAsleep = false
            self?.recompute()
        })

        let workspaceCenter = NSWorkspace.shared.notificationCenter
        tokens.append(workspaceCenter.addObserver(forName: NSWorkspace.screensDidSleepNotification, object: nil, queue: .main) { [weak self] _ in
            self?.isLockedOrAsleep = true
            self?.recompute()
        })
        tokens.append(workspaceCenter.addObserver(forName: NSWorkspace.screensDidWakeNotification, object: nil, queue: .main) { [weak self] _ in
            self?.isLockedOrAsleep = false
            self?.recompute()
        })

        tokens.append(NotificationCenter.default.addObserver(forName: .NSProcessInfoPowerStateDidChange, object: nil, queue: .main) { [weak self] _ in
            self?.isLowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled
            self?.recompute()
        })
        isLowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled

        fullscreenCheckTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.checkFullscreenCover()
            }
        }

        recompute()
    }

    func setManualPause(_ paused: Bool) {
        isManuallyPaused = paused
        recompute()
    }

    /// No clean public API exists for "is a window covering this display";
    /// this is a size-based heuristic against on-screen window bounds, which
    /// is the standard community approach. Known to be imprecise for
    /// borderless/maximized-but-still-windowed edge cases — see plan risks.
    private func checkFullscreenCover() {
        guard let windowList = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]] else {
            return
        }

        var covered = false
        for screen in NSScreen.screens {
            let screenFrame = screen.frame
            let coveringWindow = windowList.contains { info in
                guard let layer = info[kCGWindowLayer as String] as? Int, layer == 0,
                      let boundsDict = info[kCGWindowBounds as String] as? [String: CGFloat] else { return false }
                let width = boundsDict["Width"] ?? 0
                let height = boundsDict["Height"] ?? 0
                return width >= screenFrame.width && height >= screenFrame.height
            }
            if coveringWindow {
                covered = true
                break
            }
        }

        isFullscreenCovered = covered
        recompute()
    }

    private func recompute() {
        isRenderingAllowed = !(isLockedOrAsleep || isFullscreenCovered || isLowPowerMode || isManuallyPaused)
    }
}
