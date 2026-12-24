<p align="center"><img src="Resources/AppIcon.png" width="128" alt="The bezel icon: a lowercase b whose bowl is a rounded frame"></p>

<h1 align="center">bezel</h1>

<p align="center"><b>your trackpad has edges.</b><br>
<sub>A Mac menu-bar app by Apurva · free and open source</sub></p>

<p align="center">
  <a href="https://github.com/apurvamukherjee/bezel/releases/latest"><img src="https://img.shields.io/github/v/release/apurvamukherjee/bezel?label=download&color=111111&style=for-the-badge" alt="Download"></a>
  <img src="https://img.shields.io/badge/macOS-14%2B-111111?style=for-the-badge&logo=apple" alt="macOS 14+">
  <img src="https://img.shields.io/badge/license-MIT-111111?style=for-the-badge" alt="MIT">
</p>

<p align="center"><img src="docs/film.gif" width="100%" alt="The bezel film, in 3D: a laptop's trackpad reads 'Your trackpad has edges.' as its four edges light up, then a finger slides up the right edge and the volume rises, and up the left edge and the screen brightens"></p>

<p align="center"><a href="https://github.com/apurvamukherjee/bezel/releases/latest/download/bezel-film.mp4"><b>▶ Watch the film, with sound</b></a> &nbsp;·&nbsp; <a href="https://github.com/apurvamukherjee/bezel/releases/latest"><b>⬇ Download for Mac</b></a></p>

<br>

<p align="center"><img src="docs/edge-volume.jpg" width="100%" alt="volume. Slide the right edge: a laptop playing music, its volume bar rising as a finger slides up the trackpad's right edge"></p>

<p align="center"><img src="docs/edge-keyboard.jpg" width="100%" alt="keyboard light. Slide the top edge: the laptop's keys light up as a finger slides along the trackpad's top edge"></p>

<p align="center"><img src="docs/edge-tracks.jpg" width="100%" alt="next track. Swipe the bottom edge: the next song slides onto the screen as a finger swipes along the trackpad's bottom edge"></p>

<p align="center"><img src="docs/edge-display.jpg" width="100%" alt="screen edge. The level swells out beside your finger: the black border of the screen bulges inward on the right and holds a volume bar at 66 %"></p>

<p align="center">
  <img src="docs/edge-keyboard-close-up.jpg" width="49%" alt="Close up: the key backlight follows a finger along the top edge of the trackpad">
  <img src="docs/edge-brightness.jpg" width="49%" alt="Left edge: a finger slides up it and the screen brightens">
</p>

<p align="center">Volume, brightness and the keyboard light move in the Mac's own steps,<br>with a tick from the trackpad on each one. The level can swell out of the<br>screen's own border, or stay where macOS shows it.</p>

<br>

<h3 align="center">double-tap a corner.</h3>

<p align="center">
  <img src="docs/corner-mission-control.jpg" width="49%" alt="Double-tapping the top-left corner opens Mission Control">
  <img src="docs/corner-mute.jpg" width="49%" alt="Double-tapping the top-right corner mutes the sound">
</p>

<p align="center">Mission Control, mute, Spotlight, a screenshot, an app, a link, any keys, and more.<br>Or press and hold it, for a second action.</p>

<br>

<h3 align="center">it follows your app.</h3>

<p align="center"><img src="docs/apps.svg" width="680" alt="With a browser in front, sliding along the top edge moves through its tabs"></p>

<p align="center">Tabs in browsers, seeking in IINA, zoom in Figma, Preview and Sketch.<br>Or give any app edges of its own.</p>

<br>

<h3 align="center">your trackpad is the settings window.</h3>

<p align="center"><img src="docs/settings-trackpad.jpg" width="100%" alt="any edge. any job. The settings window: a live drawing of the trackpad with a job on every edge and an action in every corner, a finger on its right edge, and that edge's settings under it"></p>

<p align="center">
  <img src="docs/settings-apps.jpg" width="49%" alt="every app gets edges of its own. The Apps pane, with Preview opened: zoom on its right edge, two shortcuts of its own on the bottom one">
  <img src="docs/menu.jpg" width="49%" alt="at a glance. The menu shows what every edge does now: a small drawing of the trackpad, then pause, off in this app, and keep this Mac awake">
</p>

<p align="center">Click an edge or a corner to change it. Touch the real one to see your finger on it.</p>

<br>

<h3 align="center">and it costs nothing.</h3>

<p align="center"><img src="docs/costs.svg" width="100%" alt="0.0 % CPU while idle, 11 MB of memory, 0 timers and 0 polling, about 5 ns per touch frame off the edges"></p>

<p align="center"><sub>Nothing runs between touches. The touch path is benchmarked in CI on every push.</sub></p>

<br>

---

## Install

<p align="center"><img src="docs/dmg.png" width="620" alt="The bezel install window: the bezel by Apurva wordmark above the app icon, with an arrow pointing to the Applications folder"></p>

1. Download the **DMG** from [Releases](https://github.com/apurvamukherjee/bezel/releases/latest) and drag bezel to Applications.
2. This early build isn't notarized yet, so macOS blocks it the first time. Go to **System Settings → Privacy & Security** and click **Open Anyway**, or run `xattr -dr com.apple.quarantine /Applications/Bezel.app` once.
3. Slide the right edge: volume, brightness and the keyboard light work straight away. Allow **Accessibility** for the rest, as macOS needs it before an app can press keys for you or hold the pointer still. From macOS 27.3 it lives under **Privacy & Security → System & App Protection Override**.

bezel lives in the menu bar as a small **b**. Settings is in its menu.

<details>
<summary><b>Every gesture</b></summary>
<br>

| Where | Gesture | Does |
|---|---|---|
| Right edge | Slide up or down | Volume, in the same 16 steps as the keys |
| Left edge | Slide up or down | Brightness of the screen under the pointer, external monitors included |
| Top edge | Slide sideways | Keyboard backlight, or the app's own job: tabs in browsers, zoom in Figma, Preview and Sketch, seeking in IINA |
| Bottom edge | Slide sideways | Next or previous track |
| Bottom edge | Tap (optional) | Left third: previous. Middle: play or pause. Right third: next |
| Corners | Double-tap, or press and hold | An action of your choice, below |
| Title bar | Two-finger swipe (optional) | Up fills the screen, sideways takes a half, diagonally a quarter, down restores. Again for ⅔ and ⅓; further sideways throws it to the next display |
| Magic Mouse | Slide a side (optional) | The same jobs as those edges |

**Any edge can do any of these,** everywhere or only in one app, in either direction: volume, brightness, keyboard light, microphone level, change track, arrow keys, switch apps, switch desktops, switch tabs, zoom, undo and redo, or two shortcuts of your own.

**A corner can** mute, mute the microphone, switch sound output, play or pause, skip a track either way, open Mission Control, app windows, the desktop, Spotlight or the emoji picker, fill the screen or half of it with the window in front, take a screenshot, copy part of the screen, keep the Mac awake, switch Light and Dark, lock the screen, sleep the display, press any keys, run a shortcut, or open an app or a link.

- **Feels native.** Volume, brightness and the keyboard light go through the same keys your keyboard sends, so macOS shows its own HUD and moves in its own steps. Each step ticks the trackpad's haptic engine. With levels on the edge of the screen, bezel sets them itself, four times as finely.
- **Pointer stays put** while you slide.
- **Only deliberate slides count.** A slide must start inside the edge band and run along the edge. Fingers dragged onto the edge, inward swipes, two-finger gestures, touches right after typing, and drags with the button down are all left alone.
- **Fine control.** Hold ⇧⌥ while sliding for quarter steps, or turn on *Precise sliding*.
- **Stays out of the way.** Everything rests while a game is in front, and in any app you choose, from Settings or straight from the menu. Or pause it for a while: 15 minutes, an hour, until tomorrow morning.
- **External monitors.** DDC/CI on Apple silicon, gamma dimming for monitors that ignore DDC, and dimming below zero. Bezel steps aside when MonitorControl or BetterDisplay is running, and leaves the gamma table to f.lux.
- **Settings:** edge width (in millimetres, so it is the same on every trackpad), sensitivity, where on the side edges a slide may start, haptic strength, a key to hold, open at login. Export them to a file, import them on another Mac, or start over.

</details>

<details>
<summary><b>What it costs, measured</b></summary>
<br>

Measured on a MacBook (Apple silicon, macOS 26.7) with `scripts/measure-idle.sh`, over 60 seconds with bezel idle in the menu bar: **0.0 % CPU, 11 MB of memory, about one wake-up every five seconds.**

The touch path is benchmarked in CI on every push (`Tests/BezelCoreTests/BudgetTests.swift`):

| Path | Budget | Measured (release) |
|---|---|---|
| A finger away from the edges, per frame | 2 µs | about 5 ns |
| Sliding, per frame | 50 µs | about 30 ns |

The design rules behind that, from [PLAN.md](PLAN.md#4-performance-and-power-budget):

- Trackpads only send frames while a finger is down, so Bezel does nothing at all while you aren't touching it.
- No polling, and no timer but the one that ends a pause. Sleep, wake, a trackpad plugged in and a display rearranged arrive as notifications.
- No permanent event tap. Clicks and scrolls are only held back for the moments a corner tap or a slide needs it.
- The menu is built when it opens; the settings window is built when it opens and released when it closes; the HUD and preview are one reused panel each, animated by the window server.
- AppKit and Core Animation, no web view.

</details>

<details>
<summary><b>Build it</b></summary>
<br>

Needs macOS 14 or later on Apple silicon, and Xcode 26 or later.

```sh
swift test                 # the gesture logic and the budget
scripts/build-app.sh       # build/Bezel.app, ad-hoc signed
scripts/make-dmg.sh        # build/Bezel-<version>.dmg
REPLAY=1 scripts/build-app.sh    # a build that plays touches, for a Mac with no trackpad
swift scripts/make-icon.swift    # the icon
swift scripts/make-promo.swift   # the flat film and docs/promo.gif (needs ffmpeg)
open build/Bezel.app
```

An ad-hoc signed build has to be allowed Accessibility again after every rebuild; a Developer ID build keeps the grant.

</details>

<details>
<summary><b>How it works</b></summary>
<br>

- `Sources/BezelCore` is pure Swift with no AppKit: the edge recognizer, the two-finger swipe recognizer, the step mapper with its dead band, a 1-Euro filter, the plan of what each edge does in the app in front, the settings and their file, the snap layouts and the DDC/CI packet framing. All of it is unit tested.
- `Sources/Bezel` is the app. It reads raw touches from the private MultitouchSupport framework, which BetterTouchTool and others have relied on for years, looked up at run time so a macOS that changes it fails softly.

The reverse-engineered touch record follows [OpenMultitouchSupport](https://github.com/Kyome22/OpenMultitouchSupport), and the DDC timings follow [MonitorControl](https://github.com/MonitorControl/MonitorControl).

</details>

<details>
<summary><b>How the film is made</b></summary>
<br>

Both films are made in code. `scripts/make-promo.swift` draws the flat one and `docs/promo.gif`. `film/` holds the 60-second 3D one: a laptop modelled in Python and rendered in Blender's Cycles, the screen and trackpad drawn live on every frame, and a song and sound effects synthesised from scratch. The GIF and the pictures of the laptop on this page come from it; the screen edge, the settings and the menu are pictures of the app itself. Nothing in it uses Apple's logo, lettering, footage or 3D files, and nothing was made by an image, video or music generator.

- **One clock.** `film/timeline.py` holds the tempo, the scenes and every gesture curve. Picture and sound both read it, so each haptic tick is heard on the frame where the level moves.
- **Rendered once, lit later.** `film/renderkeys.py` renders the laptop at about 450 moments, one picture per light. `film/core.py` and `film/comp.py` blend the two nearest renders for every frame and play the lights, so a change to the lighting, colour, screens or song needs no new render.
- **A real song.** `film/score.py` writes it at 100 BPM in A flat major around one four-note motif, with a note for each edge. `film/sound.py` mixes it with the effects and ducks it for a few hundredths of a second under every tick.

To make it again, on Debian or Ubuntu:

```sh
cd film
sudo apt-get install ffmpeg espeak-ng fluidsynth sonic-pi-samples musescore-general-soundfont fonts-noto-core fonts-jetbrains-mono fonts-inter libegl1
python3.13 -m venv venv && venv/bin/pip install -r requirements.txt
./make.sh        # about two hours on 4 CPU cores; stop and rerun it freely, finished parts are kept
```

The film lands in `film/build/bezel-film.mp4`. The renders are kept in `keys/` at the top of the repository, and both folders stay out of git. With the renders in place, a change to the screens, words, lighting, colour or song takes about 40 minutes. [film/README.md](film/README.md) explains every file and credits the samples, soundfont and fonts.

</details>

<br>

<p align="center"><sub>No network code, no analytics, no account. bezel reads where your fingers are on the trackpad to recognise gestures, and keeps nothing.<br><a href="LICENSE">MIT license</a> · made by Apurva</sub></p>
