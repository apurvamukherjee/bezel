# Bezel: product plan

A menu bar app for macOS that turns the edges and corners of the trackpad (and the sides of a Magic Mouse) into controls: volume, brightness, keyboard light, media, shortcuts and window snapping. Built for people who keep their MacBook busy all day, so it is held to a hard budget: **no CPU, no wake-ups and almost no memory while you are not touching an edge.**

Status: being built, milestone by milestone (§8). Working name "Bezel" (see [§13](#13-decisions-needed): the name is taken).

---

## 1. Why it should exist

Two apps already do this, and both prove people want it:

| | Brink (Zerowing) | EdgeBar (yMedia) | Bezel (this plan) |
|---|---|---|---|
| Price | Free | $9 once | Your call (§13) |
| Stack | Rust + Tauri (its FAQ), so its UI runs in a web view | Not published | Swift + AppKit, no web view |
| Edges | Volume, brightness, key light, media strip | Same | Same |
| Corners | Double-tap, 11 actions | 2 corners, Shortcuts | Double-tap, all 4, 12 actions + Shortcuts |
| Magic Mouse | Yes | Yes | Yes |
| External monitors | DDC, gamma dimming below 0 | DDC on main display | DDC on the display under the pointer, gamma below 0 |
| Window snapping | Title-bar swipes, dock gestures, dividers | No | Title-bar swipes with live preview, divider drag |
| Idle cost | Not published | "Almost no CPU" | Measured and published: 0.0 % CPU, 0 wake-ups/s |

What Bezel competes on: **feel and cost.** It should feel like an Apple feature (native HUD, haptic detents, no lag, no jitter), and you should be able to watch Activity Monitor and see nothing.

Facts above come from both apps' sites, FAQs and changelogs. Sources are listed in §14.

---

## 2. What it does (v1.0)

### Edges: slide with one finger that starts in the edge band
| Edge | Gesture | Control |
|---|---|---|
| Right | Slide up/down | Volume, 16 steps like the keys |
| Left | Slide up/down | Brightness of the display under the pointer (built-in, Apple displays, DDC monitors; past 0 % it dims with gamma) |
| Top | Slide left/right | Keyboard backlight |
| Bottom | Slide left/right | Scrub the playing track (needs a spike to confirm it works, see §7). Fallback: swipe to skip |
| Bottom | Tap left / middle / right third | Previous / play-pause / next (off by default; stray taps were a complaint about both rivals) |

### Corners: double-tap a 12 mm square in a corner
Actions: Off, Mute, Mute mic, Play/pause, Next track, Mission Control, App windows, Show desktop, Spotlight, Screenshot, Lock screen, Sleep display, Run a Shortcut.
Defaults: top-right Mute, top-left Mission Control, bottom corners Off.

### Magic Mouse
Slide along the left or right side of the mouse's surface for brightness or volume. The top of the mouse stays scroll-only.

### Windows (toggle, off by default)
- Two-finger swipe while the pointer is on a window's title bar: up fills the screen, left/right take halves, diagonals take quarters, down restores. A translucent preview shows where the window will land before you lift your fingers.
- Drag the line between two side-by-side windows to resize both.

### Feel
- Haptic tick on every step through the trackpad's actuator: Off / Light / Medium / Strong.
- Fine control: hold ⇧⌥ to split each step into four. "Precise sliding" makes that the default.
- The pointer stays where it was while you slide.
- Level shown in a native HUD near the edge you touched, or in the system's place.

### Settings
Edge band width, sensitivity, active area (All, ¾, ½, ¼, from bottom or top), swap left and right, reverse swipe, require Fn or ⌥, palm rejection after typing, haptic strength, corner actions, per-edge on/off, Magic Mouse on/off, window gestures on/off, open at login, check for updates.

### Not in v1.0
Per-app mappings, custom gestures, Intel Macs (see §13), Windows/Linux.

---

## 3. How it feels: the interaction spec

All distances are in **millimetres on the glass**, using the device's surface size (`MTDeviceGetSensorSurfaceDimensions`; the built-in trackpad here reports 142.7 × 85.1 mm). A percentage would feel different on a 13" and a 16" trackpad. The values below are starting values, to be tuned on real hardware.

| Value | Start | Range in Settings |
|---|---|---|
| Edge band width | 6 mm | 3–12 mm |
| Corner square | 12 mm | n/a |
| Claim distance (movement along the edge before a slide counts) | 2.5 mm | n/a |
| Direction test | along ≥ 2 × across | n/a |
| Tap: max time / max movement | 180 ms / 1.5 mm | n/a |
| Double-tap: max gap / max distance | 300 ms / 6 mm | n/a |
| Full scale: 16 steps over | 55 % of the edge length | Sensitivity 0.5–2× |
| Step hysteresis | 0.35 of a step | n/a |
| Palm window after a key press | 400 ms | On/off |

### Gesture state machine (one per device)
```
idle ──finger lands in edge band, alone, no button down, no recent key──▶ armed
armed ──moves ≥ claim distance along the edge──▶ sliding   (pointer frozen, events swallowed)
armed ──moves across the edge first / second finger lands / leaves band early──▶ rejected
armed ──lifts quickly without moving, inside a corner──▶ tap (a second tap within the gap = double-tap)
sliding ──each frame──▶ new level; tick + HUD only when the step changes
sliding ──lift / second finger / device lost──▶ idle (pointer released)
rejected ──all fingers lift──▶ idle
```

Rules taken from EdgeBar's bug history (their changelog is a list of what goes wrong):
- **Only along-edge slides count.** A sideways swipe, the pointer dragged onto the edge, and the two-finger swipe from the right edge that opens Notification Center never change anything.
- **One finger only.** A second finger ends the slide and gives the touch back to the system.
- **No mouse button held** (`CGEventSourceButtonState`), so a click-and-drag that crosses the edge never counts.
- **Palm rejection**: ignore touches that start within 400 ms of a key press.
- **0 % and 100 % must be reachable.** The level is clamped, not rounded short of the ends.

### Jitter: each cause and its fix
| Cause | Fix |
|---|---|
| Sensor noise in the finger position | 1-Euro filter on the position (adapts: smooth when slow, sharp when fast) |
| Level flipping between two steps | Snap to steps with 0.35-step hysteresis, so the level and the tick never chatter |
| Pointer drifting before the claim | Remember the pointer at touch-down; on claim, warp back and freeze (`CGWarpMouseCursorPosition` + `CGAssociateMouseAndMouseCursorPosition(false)`) |
| Main-thread hitch | The gesture runs on the touch thread; the main thread is touched only when a step changes (at most 64 times per slide) |
| Slow audio device (Bluetooth, USB) | CoreAudio writes on their own queue, newest value wins |
| Slow DDC monitor | Latest-value-wins queue, about 50 ms per write (MonitorControl's numbers) |

---

## 4. Performance and power budget

This is the product. Every milestone has to pass these numbers before it merges.

| Measure | Budget | How it is measured |
|---|---|---|
| CPU, nobody touching | 0.0 % | `top -stats cpu` over 10 min |
| Wake-ups, nobody touching | 0 per second | `top -stats idlew`, `powermetrics --samplers tasks` |
| CPU, using the trackpad normally (not on an edge) | < 0.3 % | same, while scrolling and pointing |
| Cost per touch frame, not on an edge | < 2 µs | benchmark in `BezelCore` tests |
| Cost per touch frame, sliding | < 50 µs | same |
| Memory, settings closed | < 25 MB | `footprint`, Activity Monitor "Memory" |
| Touch to new volume | ≤ 1 frame (8 ms) | signposts in Instruments |
| HUD | 120 Hz on ProMotion, no dropped frames | Instruments, Core Animation |
| App size | < 5 MB | the DMG |
| Energy Impact | "Low" in Activity Monitor at all times | Activity Monitor |

### Measured already, on this MacBook (macOS 26.7.3)
- The trackpad framework loads and every function Bezel needs is there.
- Touch frames arrive every 8 ms (125 Hz) while a finger is down, and **stop when no finger is down**. So listening costs nothing while idle.
- A minimal touch listener cost 0.2 % CPU while the trackpad was in use.
- The haptic actuator opens and fires (`MTActuatorActuate` returns 0 for IDs 1, 3 and 6). How each ID feels still needs a hand on the trackpad.

### The rules that keep it near zero
1. **Nothing runs on a timer.** No polling, no `Timer`, no periodic checks. Everything is driven by an event: a touch frame, sleep or wake, a device being plugged in, a display change.
2. **No permanent event tap.** A tap that sees every mouse or scroll event puts Bezel in the path of all input. Instead:
   - Freezing the pointer is a single call while sliding; it needs no tap.
   - Swallowing scroll events during a slide uses a tap that is created disabled and switched on only for the length of the slide.
   - Palm rejection asks `CGEventSourceSecondsSinceLastEventType(…, keyDown)` once, at touch-down, instead of watching the keyboard. (Spike: confirm it needs no Input Monitoring permission.)
   - Window gestures read two-finger movement from the same touch data, and ask Accessibility what is under the pointer once, when the gesture starts.
3. **The touch callback does almost nothing.** No allocation, no Swift arrays, no ARC traffic, no locks, no logging. Read the touches through a buffer pointer, check the edge band, and return. The common case (a finger in the middle of the trackpad) exits after a few comparisons.
4. **The main thread only hears about changes.** The recognizer emits at most one event per step change, tap or double-tap.
5. **Slow work goes to its own queue**, newest value wins: CoreAudio, DisplayServices, DDC, Accessibility window moves.
6. **The HUD is built once**: an `NSPanel` with Core Animation layers. It is shown and hidden, never rebuilt. No SwiftUI in the HUD: animation runs in the window server, not in Bezel. While a finger drives it, implicit animations are off, so the bar follows the finger with no easing lag.
7. **Settings live only while open.** The SwiftUI settings window is created when opened and released when closed.
8. **Everything else loads on first use**: DDC, Accessibility window lookups, the now-playing reader, the haptic actuator.
9. **Sleep, wake, plug-in.** Stop the devices before sleep. Restart after wake, plug-in or display change, debounced (MiddleClick uses 2 s after a plug-in and up to 10 s after wake; Bezel starts with the same values and tunes them). An IOKit notification on `AppleMultitouchDevice`, never polling.
10. **The pointer is always given back.** Any stop (lift, sleep, device removed, quit, crash handler) releases the pointer freeze, so a bug can never leave the pointer stuck.

### How other always-on Mac utilities stay cheap, and what Bezel takes from them
- **Rectangle, Loop**: nothing runs until a hotkey or a drag, so they sit at 0 % between uses. Bezel works the same way: touch frames are the only trigger.
- **Stats and other system monitors**: they poll sensors on a timer, so they always cost something. Bezel has nothing to poll and uses no timer.
- **Tauri and Electron apps** (Brink is Tauri): the UI lives in a WebKit process that holds tens of MB even when hidden. Bezel draws with AppKit and Core Animation only.
- **SwiftUI `MenuBarExtra`** keeps a SwiftUI scene alive for the menu. Bezel uses a plain `NSStatusItem` with an `NSMenu` and a static template icon that never redraws.
- **Apple's Energy Efficiency Guide for Mac Apps**: prefer events to polling, let App Nap work, give background work a low quality-of-service class, and coalesce work. Bezel's output queues run only while a finger is down.
- **Build**: whole-module optimisation, dead-code stripping, stripped symbols, the core linked statically, no dynamic frameworks to load at launch.

---

## 5. Architecture

```
MultitouchSupport ──frames (touch thread, 125 Hz while touching)──▶ TouchEngine
                                                                      │  per-device GestureRecognizer (BezelCore, pure)
                                                                      ▼  emits only on change
                                                                 Dispatcher (main)
          ┌──────────────┬───────────────┬───────────────┬────────────┼──────────────┬───────────────┐
       Volume        Brightness       Backlight         Media      Corners       Windows          HUD + Haptics
     (CoreAudio,   (DisplayServices, (CoreBrightness  (media keys, (Mission     (Accessibility,  (NSPanel + CALayer,
      own queue)    DDC, gamma)       client)          scrub spike) Control…)    preview panel)   MTActuator)
```

### Repository layout
```
bezel/
  Package.swift
  Sources/BezelCore/            pure Swift, no AppKit, unit tested with `swift test`
    EdgeRecognizer.swift        the state machine in §3; SwipeRecognizer is its two-finger sibling
    Geometry.swift              bands, corners, active area, millimetres
    StepMapper.swift  LevelSlide.swift  OneEuroFilter.swift   travel to steps to levels
    Plan.swift                  what every edge does now: the settings, seen through the app in front
    Settings/                   jobs, corner actions, reading, writing, migrating, the settings file
  Sources/Bezel/                the macOS app
    App/                        lifecycle, the menu, pausing, permission, PlanStore
    Touch/                      devices, one DeviceSession per trackpad, one SlideRunner per slide
    Outputs/                    sound, displays, DDC, keyboard light, keys, corner actions
    Feedback/                   haptics, the two level displays
    Trackpad/                   the drawing in the menu and in Settings, and what things are called
    Windows/                    snapping and its preview
    Settings/                   SwiftUI, created on open
    Debug/Replay.swift          plays touches; compiled only into Bezel-replay.app
  Tests/BezelCoreTests/         touch traces replayed as tests, and the budget
  scripts/                      building, packing, measuring
  PLAN.md
```

### Stack
- Swift 6 (strict concurrency), AppKit for the app, SwiftUI only in Settings and Onboarding.
- No dependencies except, possibly, Sparkle for updates. **Sparkle 2** adds about 3 MB to the app and gives signed, delta updates. The alternative is a check against GitHub Releases (about 100 lines, no dependency), but then installing the update is a hand-rolled, security-sensitive installer. Recommendation: Sparkle.
- Settings stored in `UserDefaults`, no database.
- Logging through `os.Logger` with signposts; no log I/O in the touch path.

### The private APIs Bezel depends on
| API | For | Risk | Fallback |
|---|---|---|---|
| MultitouchSupport (`MTDeviceCreateList`, `MTRegisterContactFrameCallback`, `MTDeviceStart/Stop`, `MTDeviceGetSensorSurfaceDimensions`) | all touch input | Apple nearly blocked it in 10.13.2 and backed off after BetterTouchTool's developers objected. Works on 26.7.3 | none; this is the product |
| `MTActuatorCreateFromDeviceID / Open / Actuate` | haptic strength | private | `NSHapticFeedbackManager` (no strength control) |
| DisplayServices `Get/SetBrightness` | built-in brightness | private, used widely | IOKit `IODisplaySetFloatParameter` |
| CoreBrightness `KeyboardBrightnessClient` | keyboard light | private | none |
| `IOAVServiceCreateWithService / WriteI2C` | DDC on Apple silicon | private; MonitorControl's matching logic is the reference (MIT) | gamma dimming only |
| `CGSetDisplayTransferByTable` | dimming below 0 % | public | n/a |
| MediaRemote | scrub position | **reading is blocked for third-party apps since macOS 15.4**; reports conflict on whether sending still works | media keys for play/pause/next; scrub becomes swipe-to-skip |
| CoreDock notifications / `SACLockScreenImmediate` | show desktop, app windows, lock | private | key shortcuts, `open -a` |

Not on the Mac App Store: the sandbox forbids private frameworks and Accessibility control.

---

## 6. Permissions and onboarding
- **Accessibility**: needed to swallow events, post the Spotlight shortcut, and move windows. Asked once, in onboarding, with a live picture of the trackpad that lights up the edge you touch, so the first slide happens on that screen.
- **Not asked for**: Input Monitoring (spike in §4 rule 2 confirms), Screen Recording, Automation, network (except update checks).
- The app works partly without Accessibility (levels and haptics). Settings says plainly which features wait for it.

Signing matters here. An ad-hoc or self-signed build loses its Accessibility grant on every update; Visor has this problem. **A Developer ID certificate ($99 a year) and notarization are required for a product**, so the grant survives updates.

---

## 7. Spikes: questions to answer with code before building on them
Each is a few hours, done in M0 or at the start of its milestone.
1. **Scrubbing**: can a third-party app on macOS 26 read the playing position and seek (MediaRemote send, `/usr/bin/perl` adapter, AppleScript per player)? If not, the bottom edge ships as swipe-to-skip.
2. **Palm rejection without permission**: does `CGEventSourceSecondsSinceLastEventType` report key presses without Input Monitoring?
3. **Pointer freeze without Accessibility**: does `CGAssociateMouseAndMouseCursorPosition` work without the grant?
4. **Haptic IDs**: which `MTActuatorActuate` IDs feel Light, Medium, Strong on the built-in trackpad and the Magic Trackpad.
5. **Magic Mouse**: its family ID, surface size and how its touches map to its sides.
6. **Swallowing scrolls during a slide**: whether the tap needs to exist at all, or whether freezing the pointer is enough for apps not to scroll.

---

## 8. Milestones
Each ends with the §4 budget passing and a build you can install.

### Where it stands (2026-12-20)
| # | State | Still to do |
|---|---|---|
| M0 | Done: package, CI (lint, build, test in release), budget tests, `measure-idle.sh` | Spikes 2 and 3 need a fresh install; spike 4 needs a hand on the trackpad |
| M1 | Built | Tune step travel, band width and haptic ids by hand |
| M2 | Built: corners, tap-to-click guard, swipe to skip, optional strip taps | Scrubbing (spike 1) |
| M3 | Built: menu, settings window, open at login, settings on first launch, a live trackpad picture | |
| M4 | Built: DisplayServices, DDC, gamma, dimming below zero, own HUD | Try on a DDC monitor, an HDMI one and one that ignores DDC |
| M5 | Built | Try on a Magic Mouse; confirm its family id |
| M6 | Built: title-bar swipes, preview, restore | Divider drag is deferred: it needs a click tap that is always on, which breaks rule 2 of §4 |
| M7 | Partly: sleep, wake, plug-in, user switching, signals, Accessibility revoked | A week of daily use |
| M8 | Not started | Developer ID, notarization, updates, website |

### Added in 0.4 (2026-12-24)
- Any job on any edge: volume, brightness, keyboard light, microphone level, tracks, arrow keys, apps, desktops, tabs, zoom, undo, or two shortcuts of the person's own. Each edge can be reversed.
- Rules per app: different jobs, or none. They win over the built-in ones. The menu can switch the trackpad off for the app in front.
- Corners can be held as well as double-tapped, and have nine new actions: press keys, previous track, fill or halve the window in front, copy part of the screen, emoji, keep awake, Light or Dark.
- A second way to show levels: the display's edge swells beside the finger (`EdgeHUD`). The level is then set directly instead of through the keys, in 64 steps with a tick on every fourth.
- Volume, brightness and the keyboard light work before Accessibility is allowed, by the same direct route.
- The settings window is built around the trackpad: click a part of the drawing to change it, touch the real one to see your finger on it.
- Settings can be exported, imported and reset. Preferences from 0.3 are carried over (`SettingsMigration`).
- `Plan` is the one place that decides what an edge does, from the settings and the app in front. `Bezel-replay.app` plays touches through the real app on a Mac with no trackpad, which is how it is pictured and checked in CI.

### Added after the research of 2026-12-20
- Fixed: haptic waveforms (3 is a buzz; now 4/5/6 with zero arguments, one tick per frame, reopen on failure), event taps on their own thread, a pointer snap-back for macOS 26, Accessibility guidance for 27.3, f.lux left alone.
- New: corners open an app or a link; the top edge follows the app in front; edges rest in games and in chosen apps.
- Still open: Developer ID and notarization (needed for a Homebrew cask since 2026-09-01); thumb rejection by contact size, which needs calibration by hand; scrubbing, which needs ungive/mediaremote-adapter on 15.4+; a model list for M5 Pro/Max, where gamma silently does nothing (built-in screens only, so Bezel is unaffected today).

| # | Milestone | Done when |
|---|---|---|
| M0 | Repo, `BezelCore` package, trace recorder, `measure-idle.sh`, spikes 2–4 | `swift test` runs; a recorded trace replays; the idle numbers can be measured |
| M1 | Touch engine + right, left and top edges + HUD + haptics + pointer hold | Volume, brightness and key light slide smoothly on the built-in trackpad; budget passes |
| M2 | Corners (double-tap, all actions) + bottom media strip (spike 1 decides scrub or skip) | All 12 actions work; no stray taps in a day of normal use |
| M3 | Menu bar, Settings, onboarding, open at login | A new user goes from download to first slide in under a minute |
| M4 | External monitors: DDC, gamma below 0, hands off to MonitorControl or BetterDisplay if running | Brightness follows the pointer across displays without flicker |
| M5 | Magic Mouse | Side slides work; scrolling is untouched |
| M6 | Window snapping with preview, divider drag | Snaps work in Safari, Xcode, VS Code, Terminal, Finder; no snap while scrolling normally |
| M7 | Hardening: sleep/wake, plug-in, lid closed, several displays, fast user switching, Accessibility revoked while running | A week of daily use with nothing stuck and no crash |
| M8 | Release: Developer ID, notarized DMG, Sparkle feed, website, Homebrew cask | A signed update installs and Accessibility is still granted afterwards |

---

## 9. Testing
- **Unit tests (`BezelCore`)**: the recognizer fed recorded traces covering a slide, a tap, a double-tap, a palm, a two-finger swipe from the right edge, a drag onto the edge, a slide that leaves the band, and a second finger mid-slide. Each asserts exactly what is emitted.
- **Benchmarks**: ns per frame for the idle path and the slide path, failing if they exceed §4.
- **Budget script**: `scripts/measure-idle.sh` launches the release build and records CPU, wake-ups and memory over 10 minutes idle and 2 minutes of scripted use.
- **Hardware matrix** (by hand before each release): built-in Force Touch trackpad, Magic Trackpad (Lightning and USB-C), Magic Mouse, one DDC monitor over USB-C/DisplayPort, one over HDMI, one display that ignores DDC, a Bluetooth headset (slow volume).
- **CI**: GitHub Actions on macOS: build, lint, `swift test`.

---

## 10. Distribution
- Signed with Developer ID, notarized, shipped as a DMG on GitHub Releases.
- Updates through Sparkle, checked once a day with a scheduled background task (no timer of Bezel's own).
- Homebrew cask after 1.0.
- A one-page website with a demo you can drag in the browser (Brink has one; it sells the idea in seconds).

## 11. Privacy
No analytics, no account, no network except the update check. Nothing about touches or keys is stored or sent. The site and the onboarding both say this.

## 12. Risks
| Risk | Effect | Mitigation |
|---|---|---|
| Apple closes MultitouchSupport | App stops working | It has survived since 10.5; BetterTouchTool depends on it. Watch every macOS beta |
| Name conflict ("Bezel" by Nonstrict) | Store and trademark trouble, confused users | Rename before launch (§13) |
| Scrubbing is blocked | Bottom edge does less than Brink's | Swipe-to-skip and taps still work |
| Window snapping clashes with macOS tiling | Two systems fight over a window | Off by default; skip windows the system is tiling |
| Pointer left frozen by a bug | The Mac feels broken | Rule 10 in §4, plus a test that kills the app mid-slide |
| Accessibility grant lost on update | Every update breaks the app | Developer ID signing |

---

## 13. Decisions needed
Until each is decided, the build follows the recommendation given for it.

1. **Name.** "Bezel" is already a well-known Mac app: *Bezel • Phone Mirror* by Nonstrict, on the Mac App Store since 2023, now at version 4.0. Shipping a second "Bezel" invites a trademark complaint and users installing the wrong app. Keep "Bezel" as the codename and choose the public name before M8.
2. **Price.** Brink is free; EdgeBar is $9 once. Free and open source, free and closed, or paid.
3. **Minimum macOS.** Both rivals support 13. Recommendation: **14 (Sonoma)**, for SwiftUI's `@Observable` in Settings. It costs a small share of Macs.
4. **Intel Macs.** Brink supports them. Intel needs a second DDC path and testing on hardware nobody here has. Recommendation: Apple silicon only for 1.0.
5. **Apple Developer account** ($99 a year), needed for M8.
6. **License**: decided, MIT.

---

## 14. Sources
- Brink: [product page](https://zerowing.in/brink/), [releases](https://github.com/MuhammadaliMS/brink-releases/releases), [Product Hunt](https://www.producthunt.com/products/brink-2).
- EdgeBar: [site](https://edgebar.xyz/), [FAQ](https://edgebar.xyz/faq), [Product Hunt](https://www.producthunt.com/products/edgebar).
- Window snapping references: [Swish](https://highlyopinionated.co/swish/), [Loop](https://github.com/MrKai77/Loop), [Rectangle](https://rectangleapp.com/).
- Implementation references: [OpenMultitouchSupport](https://github.com/Kyome22/OpenMultitouchSupport) (MIT, touch record layout), [MiddleClick](https://github.com/artginzburg/MiddleClick) (restart timing), [MonitorControl](https://github.com/MonitorControl/MonitorControl) (MIT, DDC).
- Name: [Bezel • Phone Mirror on the App Store](https://apps.apple.com/app/apple-store/id6476268685), [Nonstrict's Bezel 4.0 post](https://nonstrict.eu/blog/2026/launching-bezel-4.0/).
- MediaRemote limits since macOS 15.4: [EleksTubeHAX issue #19](https://github.com/fuisl/EleksTubeHAX/issues/19) and similar reports. The evidence is anecdotal, hence spike 1.
