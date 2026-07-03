import Foundation

/// Forces macOS to re-read the Aerial store after it's been patched.
/// launchd's KeepAlive auto-restarts WallpaperAgent, so killing it is safe
/// and idempotent — confirmed on-device (Milestone 0) that both WallpaperAgent
/// and WallpaperAerialsExtension restart together at the same timestamp as
/// a config write.
struct WallpaperAgentReloader {
    func reload() throws {
        try killAll("WallpaperAgent")
        try killAll("WallpaperAerialsExtension")
    }

    private func killAll(_ processName: String) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/killall")
        process.arguments = [processName]
        try process.run()
        process.waitUntilExit()
        // Exit code 1 just means "no matching process" — not an error for our purposes.
    }
}
