# Prism

A personal animated wallpaper app for macOS — video wallpapers on the desktop and lock screen, a library, playlists, and an import pipeline, styled with native macOS 26 Liquid Glass.

This is a personal-use project (inspired by apps like Backdrop/Wallux), not an App Store product — see the [lock screen risk disclaimer](#️-lock-screen-risk-disclaimer) below for why.

- **Bundle identifier:** `com.liamchristie.prism`
- **Deployment target:** macOS 26 (Tahoe)

## ⚠️ Disclaimer — use at your own risk

This project is **not affiliated with, endorsed by, or supported by Apple Inc.** "macOS" and related marks belong to Apple. Prism is an independent, unofficial personal project.

Part of this software (`LockScreenSync/`) works by reading and writing macOS's internal, undocumented Aerial wallpaper store — a mechanism Apple has not published a public API for and does not support third-party use of. By building, running, or modifying this software, you acknowledge and agree that:

- **You use this software entirely at your own risk.** It is provided "AS IS," with no warranty of any kind, express or implied — see the [LICENSE](LICENSE).
- **This may violate Apple's software license terms.** Reverse-engineering and modifying undocumented system components is unsupported and may be against the terms you agreed to when using macOS. You are responsible for your own compliance.
- **Apple can break this at any time.** A macOS update can change the Aerial store's format, validation, or behavior without notice, with no guarantee Prism will continue to work or that it can cleanly revert your prior settings.
- **The authors/contributors are not liable for any damages** — including but not limited to a broken lock screen, lost wallpaper settings, data loss, or any other direct or indirect harm — arising from the use, misuse, or inability to use this software.
- **This software is not intended for wide redistribution or commercial use.** It was built for personal, individual use. If you fork or distribute it, you do so under the same "as is, no warranty" terms, and you are responsible for how it's used downstream.

If any of that is a dealbreaker, don't enable lock screen sync — the rest of the app (desktop wallpapers, library, playlists) doesn't touch any Apple-private mechanism.

## What it does

- Import a video (or image) and Prism transcodes/resizes it, generates a thumbnail, and adds it to your **Library**.
- Set any library item as your **desktop wallpaper** — it loops silently behind your windows, per display.
- Optionally sync the same item to your **lock screen**, by writing directly into macOS's internal Aerial wallpaper store (see the disclaimer below).
- Group items into **Playlists** that rotate on a timer or on display wake, with optional shuffle. Only one playlist can be active at a time, and activating one deactivates any manually-set wallpaper (and vice versa).
- Manage everything from a normal window (`Library` / `Upload` / `Playlist` / `Settings`) or from a menu bar quick-switcher, since the app runs as an accessory (no Dock icon, no app switcher entry).

## How it works

**Menu bar / lifecycle** — `PrismApp` is a `MenuBarExtra` + one `Window`; `AppDelegate` runs as an `.accessory` app (no Dock icon). On launch it snapshots whatever the system's current lock screen wallpaper is (so it can be restored later), starts the display/playlist/pause controllers, then re-applies whatever was last synced to the lock screen. On quit, it reverts the lock screen back to that snapshot — Prism should never permanently replace your original lock screen wallpaper.

**Import pipeline** (`Import/`) — `ImportCoordinator` validates a dropped/picked file (`ImportValidator`), transcodes it to the target resolution with `AVAssetExportSession` (`VideoTranscoder`), and generates a capped-size thumbnail (`ThumbnailGenerator`). Results are wrapped in a `WallpaperItem` and handed to `LibraryStore`.

**Library / persistence** (`Persistence/`, `Models/`) — `LibraryStore` is an `@Observable` singleton holding `items` (`WallpaperItem`), `displayAssignments` (`DisplayAssignment`), and `playlists` (`Playlist`), each persisted as its own JSON file under `~/Library/Application Support/com.liamchristie.prism/`. `LibraryExporter`/`LibraryImporter` handle exporting/importing a library as a portable bundle.

**Desktop rendering** (`DesktopRendering/`) — `DesktopWindowController` creates one borderless, always-behind, click-through `NSWindow` per screen, hosting an `AVPlayerLayer` that loops the transcoded video. `DisplayReconciler` watches for displays connecting/disconnecting and adds/removes windows accordingly, without disturbing windows on screens that didn't actually change. `PlaybackPauseController` pauses playback when appropriate (e.g. screen locked/asleep) to save CPU/GPU. `WallpaperActivator` is the single entry point for "make this item the active wallpaper," used by both manual selection and playlist rotation.

**Lock screen sync** (`LockScreenSync/`) — reverse-engineers the same undocumented Aerial wallpaper store macOS's own dynamic lock screen wallpapers use (`~/Library/Application Support/com.apple.wallpaper/`). `AerialStoreLocator` finds the store files, `AerialIndexPatcher`/`AerialEntriesPatcher` rewrite `Index.plist`/`entries.json` to point at a Prism-supplied asset (installed by `AerialAssetInstaller`), and `WallpaperAgentReloader` kicks the system agent to pick up the change. `AerialStoreBackup` captures the pre-Prism state once, and `LockScreenSyncCoordinator` is the `@MainActor` orchestrator tying backup/sync/restore to the app lifecycle (see above). This whole subsystem sits behind the `LockScreenSyncing` protocol so it can be swapped or killed without touching UI code.

**Playlists** (`Playlist/`, `Models/Playlist.swift`) — `PlaylistController` drives whichever playlist is `isEnabled` (enabling one disables any other, enforced in `LibraryStore`), advancing on an interval timer or on `NSWorkspace.screensDidWakeNotification`, in shuffled or sequential order. Rotation position resets on every app launch — it isn't persisted.

**UI** (`UI/`) — SwiftUI, organized by feature: `Library/` (grid + detail view, drag-and-drop import), `Import/` (upload flow + progress), `Playlist/` (playlist cards, detail/edit, add-to-playlist), `Settings/` (display assignment, about, the lock-screen opt-out), `MenuBar/` (the quick-switcher popover). `RootView` is the `NavigationSplitView` shell tying sections together. `ThumbnailImageCache` (`Utilities/`) is an `NSCache` wrapper so grid cells don't re-decode thumbnails from disk on every SwiftUI re-render.

## File tree

```
Prism/
├── PrismApp.swift                    # @main — MenuBarExtra + Window scenes
├── AppDelegate.swift                 # accessory lifecycle: baseline capture, revert-on-quit
├── Info.plist
├── Prism.entitlements                # sandbox disabled (needed for Aerial store + arbitrary file import)
│
├── Models/
│   ├── WallpaperItem.swift           # one imported wallpaper (source, transcode, thumbnail, sync state)
│   ├── Playlist.swift                # named rotation of item IDs + trigger + shuffle
│   ├── DisplayAssignment.swift       # which item is active on which display
│   ├── ImportMetadata.swift          # source file info captured at import time
│   └── TranscodeResolution.swift     # target resolution options
│
├── Import/
│   ├── ImportCoordinator.swift       # orchestrates validate → transcode → thumbnail → add
│   ├── ImportValidator.swift         # file type / size / codec checks
│   ├── VideoTranscoder.swift         # AVAssetExportSession wrapper
│   └── ThumbnailGenerator.swift      # capped-size thumbnail generation
│
├── Persistence/
│   ├── LibraryStore.swift            # @Observable source of truth, JSON-backed
│   ├── ApplicationSupportPaths.swift # ~/Library/Application Support/com.liamchristie.prism/ layout
│   ├── LibraryExporter.swift         # export library as a portable bundle
│   └── LibraryImporter.swift         # import a previously-exported bundle
│
├── DesktopRendering/
│   ├── DesktopWindowController.swift # per-screen borderless AVPlayerLayer window
│   ├── DesktopPlayerView.swift       # NSView wrapping the player layer
│   ├── DisplayReconciler.swift       # reacts to display connect/disconnect
│   ├── PlaybackPauseController.swift # pauses playback when locked/asleep
│   └── WallpaperActivator.swift      # single entry point for "activate this item"
│
├── LockScreenSync/                   # ⚠️ see disclaimer below
│   ├── LockScreenSyncCoordinator.swift  # orchestrator + LockScreenSyncing protocol boundary
│   ├── AerialStoreLocator.swift         # finds com.apple.wallpaper store files
│   ├── AerialIndexPatcher.swift         # rewrites Index.plist / Index_v2.plist
│   ├── AerialEntriesPatcher.swift       # rewrites entries.json
│   ├── AerialAssetInstaller.swift       # installs Prism's asset into the store
│   ├── AerialStoreBackup.swift          # snapshots/restores the pre-Prism baseline
│   └── WallpaperAgentReloader.swift     # kicks the system agent to reload
│
├── Playlist/
│   └── PlaylistController.swift      # drives rotation for the enabled playlist
│
├── UI/
│   ├── RootView.swift                # NavigationSplitView shell (sidebar + detail)
│   ├── Library/                      # grid, detail view, drag-and-drop
│   ├── Import/                       # upload flow, config, progress
│   ├── Playlist/                     # playlist cards, detail, add-to-playlist
│   ├── Settings/                     # display assignment, about, lock-screen opt-out
│   ├── MenuBar/                      # menu bar quick-switcher popover
│   └── Components/                   # shared small views (e.g. inline-editable field)
│
├── Utilities/
│   ├── ThumbnailImageCache.swift     # NSCache wrapper to avoid re-decoding on every re-render
│   └── FourCharCode+String.swift
│
└── Resources/
    ├── prism-mark.svg                # master source for the app icon / menu bar mark
    └── Assets.xcassets/              # AppIcon, MenuBarIcon, SidebarLogo, AccentColor
```

## Requirements

- macOS 26 (Tahoe) or later
- Xcode 26+
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`) — the `.xcodeproj` is generated from `project.yml`, not checked in

## Building

```
xcodegen generate
open Prism.xcodeproj
```

Or from the command line:

```
xcodegen generate
xcodebuild -project Prism.xcodeproj -scheme Prism -configuration Debug build
```

Whenever `project.yml` changes, re-run `xcodegen generate` before building.

To build and install a standalone copy in `/Applications`:

```
xcodegen generate
xcodebuild -project Prism.xcodeproj -scheme Prism -configuration Release build
cp -R "$(xcodebuild -project Prism.xcodeproj -scheme Prism -configuration Release -showBuildSettings | awk -F'= ' '/ BUILT_PRODUCTS_DIR/{print $2; exit}')/Prism.app" /Applications/
```

## Data storage

Everything Prism owns lives under `~/Library/Application Support/com.liamchristie.prism/`: the library catalog, display assignments, and playlists (each a JSON file), transcoded videos, thumbnails, and the lock-screen baseline backup. Nothing is written outside this folder except the lock-screen sync itself, which touches macOS's own Aerial store (see below).

## ⚠️ Lock screen risk disclaimer

Lock screen sync works by writing directly into macOS's internal Aerial wallpaper store (`~/Library/Application Support/com.apple.wallpaper/`) — an undocumented mechanism with no public API. This is:

- **Unsandboxed and unsupported** — there is no public API for this.
- **Not App Store distributable** — this app is for personal/direct use only.
- **Potentially fragile across macOS updates** — Apple could change the store's schema or start validating assets in a future release.

The app backs up `Index.plist`/`Index_v2.plist` the first time it ever runs (see `LockScreenSync/AerialStoreBackup.swift`). Quitting Prism automatically restores that baseline, and relaunching re-applies whatever was synced — Settings also has a "Turn Off Lock Screen Sync" action to stop this permanently if something looks wrong.
