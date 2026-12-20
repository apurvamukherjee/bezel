<p align="center"><img src="Resources/AppIcon.png" width="128" alt=""></p>

# Bezel

Turn the edges and corners of your Mac's trackpad into controls. Slide the right edge for volume, the left for brightness, the top for the keyboard light; swipe the bottom to change track; double-tap a corner for Mission Control, mute, lock and more.

Bezel is written for a Mac that runs all day. It has no timers and no polling, and nothing runs while your fingers are away from the edges.

> **Status: early.** Everything below is built, and the logic is tested. The feel (step size, haptic strength, edge width) still needs tuning on real hands, and nothing has been released yet.

## What it does

| Where | Gesture | Does |
|---|---|---|
| Right edge | Slide up or down | Volume, in the same 16 steps as the keys |
| Left edge | Slide up or down | Brightness of the screen under the pointer, external monitors included |
| Top edge | Slide sideways | Keyboard backlight, or the app's own job: tabs in browsers, zoom in Figma, Preview and Sketch, seeking in IINA |
| Bottom edge | Swipe sideways | Next or previous track |
| Bottom edge | Tap (optional) | Left third: previous. Middle: play or pause. Right third: next |
| Corners | Double-tap | Mute, mute microphone, play/pause, next track, Mission Control, app windows, show desktop, Spotlight, screenshot, lock screen, sleep display, a shortcut, an app or a link |
| Title bar | Two-finger swipe (optional) | Up fills the screen, sideways takes a half, diagonally a quarter, down restores |
| Magic Mouse | Slide a side (optional) | Volume and brightness |

- **Feels native.** Volume, brightness and the keyboard light go through the same keys your keyboard sends, so macOS shows its own HUD and moves in its own steps. Each step ticks the trackpad's haptic engine.
- **Pointer stays put** while you slide.
- **Only deliberate slides count.** A slide must start inside the edge band and run along the edge. Fingers dragged onto the edge, inward swipes, two-finger gestures, touches right after typing, and drags with the button down are all left alone.
- **Fine control.** Hold ⇧⌥ while sliding for quarter steps, or turn on *Precise sliding*.
- **Stays out of the way.** Everything rests while a game is in front, and in any app you add to *Off in these apps*.
- **External monitors.** DDC/CI on Apple silicon, gamma dimming for monitors that ignore DDC, and dimming below zero. Bezel steps aside when MonitorControl or BetterDisplay is running, and leaves the gamma table to f.lux.
- **Settings:** edge width (in millimetres, so it is the same on every trackpad), sensitivity, where on the side edges a slide may start, swap sides, reverse swipe, haptic strength, a key to hold, open at login.

## What it costs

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
open build/Bezel.app
```

On first launch Bezel asks for **Accessibility**. macOS needs it before an app can post the volume and brightness keys, hold the pointer still or move windows. From macOS 27.3 the grant lives under **Privacy & Security → System & App Protection Override**: click +, add Bezel, and confirm the warnings. An ad-hoc signed build has to be allowed again after every rebuild; a Developer ID build keeps the grant.

## Privacy

Bezel has no network code, no analytics and no account. It reads where your fingers are on the trackpad to recognise gestures, and keeps nothing.

## How it works

- `Sources/BezelCore` is pure Swift with no AppKit: the edge recognizer, the two-finger swipe recognizer, the step mapper with its dead band, a 1-Euro filter, the snap layouts and the DDC/CI packet framing. All of it is unit tested.
- `Sources/Bezel` is the app. It reads raw touches from the private MultitouchSupport framework, which BetterTouchTool and others have relied on for years, looked up at run time so a macOS that changes it fails softly.

The reverse-engineered touch record follows [OpenMultitouchSupport](https://github.com/Kyome22/OpenMultitouchSupport), and the DDC timings follow [MonitorControl](https://github.com/MonitorControl/MonitorControl).

## License

Not chosen yet.
