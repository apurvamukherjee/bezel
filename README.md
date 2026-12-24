<p align="center"><img src="Resources/AppIcon.png" width="140" alt="The bezel icon: a lowercase b whose bowl is a rounded frame"></p>

<h1 align="center">bezel</h1>

<p align="center"><b>your trackpad has edges.</b><br>
Slide them for volume, brightness and the keyboard light. Double-tap a corner for anything.<br>
<sub>A Mac menu-bar app by Apurva · free and open source</sub></p>

<p align="center">
  <a href="https://github.com/apurvamukherjee/bezel/releases/latest"><img src="https://img.shields.io/github/v/release/apurvamukherjee/bezel?label=download&color=111111&style=for-the-badge" alt="Download"></a>
  <img src="https://img.shields.io/badge/macOS-14%2B-111111?style=for-the-badge&logo=apple" alt="macOS 14+">
  <img src="https://img.shields.io/badge/idle%20CPU-0.0%25-111111?style=for-the-badge" alt="Idle CPU 0.0%">
  <img src="https://img.shields.io/badge/memory-11%20MB-111111?style=for-the-badge" alt="Memory 11 MB">
  <img src="https://img.shields.io/badge/license-MIT-111111?style=for-the-badge" alt="MIT">
</p>

<p align="center"><img src="docs/promo.gif" width="680" alt="The bezel film: the trackpad's four edges light up, then sliding the right edge raises the volume on a Mac display and sliding the left edge brightens it"></p>

<p align="center"><a href="https://github.com/apurvamukherjee/bezel/releases/latest"><b>▶ Watch the full film, with sound</b></a> · <a href="https://github.com/apurvamukherjee/bezel/releases/latest"><b>⬇ Download for Mac</b></a></p>

---

### slide.
<p align="center"><img src="docs/slide.svg" width="680" alt="A finger slides up the right edge and the volume bar fills in steps"></p>

### double-tap.
<p align="center"><img src="docs/corners.svg" width="680" alt="Double-tapping the top-left corner opens Mission Control; the top-right corner mutes"></p>

### it follows your app.
<p align="center"><img src="docs/apps.svg" width="680" alt="With a browser in front, sliding along the top edge moves through its tabs"></p>

### and it costs nothing.

| | |
|---|---|
| **0.0 %** | CPU while idle |
| **11 MB** | of memory |
| **0** | timers, 0 polling: nothing runs between touches |
| **~5 ns** | per touch frame away from the edges, benchmarked in CI |

---

## Settings that look like they belong on a Mac

<p align="center">
  <img src="docs/settings-general.png" width="49%" alt="General: a live drawing of the trackpad showing which edges and corners are active">
  <img src="docs/settings-about.png" width="49%" alt="About: the b icon, the bezel wordmark and 'by Apurva'">
</p>

A sidebar in graphite, a live drawing of your trackpad that changes as you change the settings, and a menu-bar mark that dims when the edges are off.

## Install

<p align="center"><img src="docs/dmg.png" width="600" alt="The bezel install window: the bezel by Apurva wordmark above the app icon, with an arrow pointing to the Applications folder"></p>

1. Download the **DMG** from [Releases](https://github.com/apurvamukherjee/bezel/releases/latest), open it and drag bezel to Applications.
2. This early build isn't notarized yet, so macOS blocks it the first time. Open it, then go to **System Settings → Privacy & Security**, scroll down and click **Open Anyway**. Or run `xattr -dr com.apple.quarantine /Applications/Bezel.app` once.
3. When bezel asks, allow **Accessibility**: macOS needs it before an app can post the volume and brightness keys or hold the pointer still. From macOS 27.3 the grant lives under **Privacy & Security → System & App Protection Override**.

bezel lives in the menu bar as a small **b**. Settings is in its menu.

## What it does

| Where | Gesture | Does |
|---|---|---|
| Right edge | Slide up or down | Volume, in the same 16 steps as the keys |
| Left edge | Slide up or down | Brightness of the screen under the pointer, external monitors included |
| Top edge | Slide sideways | Keyboard backlight, or the app's own job: tabs in browsers, zoom in Figma, Preview and Sketch, seeking in IINA |
| Bottom edge | Swipe sideways | Next or previous track, or (optional) step through the app switcher and lift to switch |
| Bottom edge | Tap (optional) | Left third: previous. Middle: play or pause. Right third: next |
| Corners | Double-tap | Mute, mute microphone, switch sound output, play/pause, next track, Mission Control, app windows, show desktop, Spotlight, screenshot, lock screen, sleep display, a shortcut, an app or a link |
| Title bar | Two-finger swipe (optional) | Up fills the screen, sideways takes a half, diagonally a quarter, down restores. Again for ⅔ and ⅓; further sideways throws it to the next display |
| Magic Mouse | Slide a side (optional) | Volume and brightness |

- **Feels native.** Volume, brightness and the keyboard light go through the same keys your keyboard sends, so macOS shows its own HUD and moves in its own steps. Each step ticks the trackpad's haptic engine.
- **Pointer stays put** while you slide.
- **Only deliberate slides count.** A slide must start inside the edge band and run along the edge. Fingers dragged onto the edge, inward swipes, two-finger gestures, touches right after typing, and drags with the button down are all left alone.
- **Fine control.** Hold ⇧⌥ while sliding for quarter steps, or turn on *Precise sliding*.
- **Stays out of the way.** Everything rests while a game is in front, and in any app you add to *Off in these apps*.
- **External monitors.** DDC/CI on Apple silicon, gamma dimming for monitors that ignore DDC, and dimming below zero. Bezel steps aside when MonitorControl or BetterDisplay is running, and leaves the gamma table to f.lux.
- **Settings:** edge width (in millimetres, so it is the same on every trackpad), sensitivity, where on the side edges a slide may start, swap sides, reverse swipe, haptic strength, a key to hold, open at login.

## What it costs

Measured on a MacBook (Apple silicon, macOS 26.7) with `scripts/measure-idle.sh`, over 60 seconds with bezel idle in the menu bar: **0.0 % CPU, 11 MB of memory, about one wake-up every five seconds.**

The touch path is benchmarked in CI on every push (`Tests/BezelCoreTests/BudgetTests.swift`):

| Path | Budget | Measured (release) |
|---|---|---|
| A finger away from the edges, per frame | 2 µs | about 5 ns |
| Sliding, per frame | 50 µs | about 30 ns |

The design rules behind that, from [PLAN.md](PLAN.md#4-performance-and-power-budget):

- Trackpads only send frames while a finger is down, so Bezel does nothing at all while you aren't touching it.
- No timer, no polling. Sleep, wake, a trackpad plugged in and a display rearranged arrive as notifications.
- No permanent event tap. Clicks and scrolls are only held back for the moments a corner tap or a slide needs it.
- The menu is built when it opens; the settings window is built when it opens and released when it closes; the HUD and preview are one reused panel each, animated by the window server.
- AppKit and Core Animation, no web view.

`scripts/measure-idle.sh` reports a running Bezel's CPU, wake-ups and memory.

## Build

Needs macOS 14 or later on Apple silicon, and Xcode 26 or later.

```sh
swift test                 # the gesture logic and the budget
scripts/build-app.sh       # build/Bezel.app, ad-hoc signed
scripts/make-dmg.sh        # build/Bezel-<version>.dmg
swift scripts/make-icon.swift    # the icon
swift scripts/make-promo.swift   # the film and the readme teaser (needs ffmpeg)
open build/Bezel.app
```

An ad-hoc signed build has to be allowed Accessibility again after every rebuild; a Developer ID build keeps the grant.

## Privacy

Bezel has no network code, no analytics and no account. It reads where your fingers are on the trackpad to recognise gestures, and keeps nothing.

## How it works

- `Sources/BezelCore` is pure Swift with no AppKit: the edge recognizer, the two-finger swipe recognizer, the step mapper with its dead band, a 1-Euro filter, the snap layouts and the DDC/CI packet framing. All of it is unit tested.
- `Sources/Bezel` is the app. It reads raw touches from the private MultitouchSupport framework, which BetterTouchTool and others have relied on for years, looked up at run time so a macOS that changes it fails softly.

The reverse-engineered touch record follows [OpenMultitouchSupport](https://github.com/Kyome22/OpenMultitouchSupport), and the DDC timings follow [MonitorControl](https://github.com/MonitorControl/MonitorControl).

## License

[MIT](LICENSE).
