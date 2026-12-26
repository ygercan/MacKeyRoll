# MacKeyRoll

FL Studio-style live **scale highlighting** for **Logic Pro** and **GarageBand**'s Piano Roll on macOS — zero telemetry, click-through overlay, built natively with SwiftUI, AppKit, and Liquid Glass.

## Features

- **Automatic Scale Quantize following:** Reads the key and scale directly from Logic Pro / GarageBand's Piano Roll local inspector and switches automatically as you change projects or tracks, with seamless manual fallback when Scale Quantize is `Off` or the inspector is hidden.
- **28 Scales × 12 Keys:** Includes all Logic Pro scales (Major/Minor, Modes, Pentatonic & Blues, Jazz & Bebop, Symmetric, World & Exotic) with localized and alias matching across Logic versions.
- **Three Highlight Styles:** **Tint In-Key**, **Dim Out-of-Key**, and **Root Only**, with adjustable intensity, custom in-key color, optional distinct root color, optional distinct black-key color, left-edge tonic accent bar, and piano keyboard strip markers.
- **Crisp MIDI Note Cutouts:** Clips the overlay around visible MIDI notes using even-odd paths so note bars remain untinted and legible.
- **Floating Plugins Stay on Top:** Ordered immediately above Logic Pro's window at `.normal` level so plugin windows (Serum, Diva, etc.) stay above the overlay.
- **Global Toggle Shortcut:** `⌃⌥⌘O` (customizable in Settings, requires at least 2 modifiers + 1 key).
- **Live Preview:** Includes a 1-octave miniature Piano Roll preview in Settings with a Dark/Light canvas toggle.
- **Adaptive Native UI:** Uses macOS 26 Liquid Glass with macOS 15 Sequoia continuous-corner fallbacks, honoring Reduce Transparency, Increase Contrast, and Reduce Motion.

## Supported DAWs

| DAW | Bundle ID |
| --- | --- |
| Logic Pro | `com.apple.logic10` |
| Logic Pro (Creator Studio) | `com.apple.mobilelogic` |
| GarageBand | `com.apple.garageband10` |

> **System Requirements:** macOS 15.0 (Sequoia) or newer · Universal Binary (`arm64` + `x86_64`).

## Installation

### From GitHub Releases or Actions Artifacts

1. Download `MacKeyRoll-v1.0.0.zip` (or `.dmg`) from [Releases](https://github.com/ygercan/MacKeyRoll/releases) or the latest green [GitHub Actions](https://github.com/ygercan/MacKeyRoll/actions) run.
2. Move `MacKeyRoll.app` into `/Applications`.
3. Because builds are ad-hoc signed, clear the quarantine attribute if macOS blocks the first launch:
   ```bash
   xattr -dr com.apple.quarantine /Applications/MacKeyRoll.app
   ```
4. Launch MacKeyRoll and grant **Accessibility** permission in **System Settings → Privacy & Security → Accessibility**.

### Homebrew (after tap publication)

A Homebrew 6/7 Cask template is provided at `packaging/homebrew/mackeyroll.rb`. Once published to `ygercan/homebrew-tap`:

```bash
brew install --cask ygercan/tap/mackeyroll
```

### Updating an Ad-Hoc Signed Build

When replacing an existing ad-hoc signed copy of `MacKeyRoll.app`, macOS may keep a stale Accessibility permission record. If highlighting stops after updating:

1. Open **System Settings → Privacy & Security → Accessibility**.
2. Remove `MacKeyRoll` (`−`).
3. Add `/Applications/MacKeyRoll.app` back (`+`).

## Privacy & Updates

- **Zero telemetry, analytics, or crash reporting.**
- **Zero background network traffic by default.**
- Manual **Check for Updates…** and opt-in weekly checks (off by default) perform a single anonymous `HEAD` request to `https://github.com/ygercan/MacKeyRoll/releases/latest` and parse the redirect URL — no GitHub REST API tokens or rate limits.
- MacKeyRoll never modifies Logic Pro projects, audio units, or MIDI files.
- **Copy Logic AX Snapshot** in **Settings → Permissions** writes diagnostic coordinates strictly to your local clipboard.

## Shortcuts

- `⌃⌥⌘O` — Toggle scale overlay on/off (default, customizable)
- `⌘,` — Open Settings (from menu bar popover)
- `⌘Q` — Quit MacKeyRoll (from menu bar popover)

## Development & Testing

```bash
swift test --verbose
UNIVERSAL=1 CREATE_ZIP=1 CREATE_DMG=1 ./scripts/build.sh
```

Project layout follows a 3-layer SwiftPM architecture with zero third-party dependencies:

- `Sources/MacKeyRollCore/` — pure Swift scale catalog, geometry math, resolution engine, settings store, shortcut matching, and update parsing (no AppKit/SwiftUI imports).
- `Sources/MacKeyRoll/` — `System/` (Accessibility tracker, permissions, Launch at Login, global shortcuts, update checker), `Coordinator/`, and `UI/` (CoreGraphics overlay canvas, menu bar popover, `NavigationSplitView` Settings, onboarding).
- `Tests/MacKeyRollCoreTests/` — unit tests including ground-truth geometry checks against a Logic Pro 13.0.1 (`com.apple.mobilelogic`) Accessibility dump.

## License

MIT © 2026 [ygercan](https://github.com/ygercan)
