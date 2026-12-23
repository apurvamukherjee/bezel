import { base, repo } from '../base'
import { Demo } from '../components/demo/Demo'
import { Tile } from '../components/tile/Tile'
import css from './page.module.css'

const Download = () => <a className={css.get} href={`${repo}/releases/latest`}>Download for Mac</a>

export default function Home() {
  return (
    <>
      <div className={css.progress} aria-hidden />

      <header className={css.hero}>
        <nav className={css.nav}>
          <span className={css.mark}><img src={`${base}/icon.png`} width={40} height={40} alt="" />bezel</span>
          <a href={repo}>GitHub</a>
        </nav>
        <div className={css.stage}>
          <div>
            <h1 className={css.title}><span>your </span><span>trackpad </span><span>has edges.</span></h1>
            <p className={css.lede}>Slide them for volume, brightness and the keyboard light. Double-tap a corner for anything.</p>
            <Download />
            <small className={css.needs}>Free and open source. macOS 14 or later, Apple silicon.</small>
          </div>
          <Demo />
        </div>
      </header>

      <main>
        <section className={css.wall} aria-label="What bezel does">
          <Tile name="volume" alt="Volume: slide the right edge." />
          <Tile name="brightness" alt="Brightness: slide the left edge." />
          <Tile name="external-displays" alt="External displays, too: same edge, whichever screen you point at." />
          <Tile name="keyboard-light" alt="Keyboard light: slide the top edge." />
          <Tile size="third" name="browser-tabs" alt="Tabs: the top edge, in your browser." />
          <Tile size="third" name="zoom-in-design-apps" alt="Zoom: the top edge, in design apps." />
          <Tile size="third" name="seek-in-video" alt="Seek: the top edge, in your player." />
          <Tile name="next-track" alt="Next track: swipe the bottom edge." />
          <Tile name="tap-the-bottom-edge" alt="Tap the bottom edge: previous on the left, play in the middle, next on the right." />
          <Tile size="full" name="app-switcher" alt="Switch apps: swipe the bottom edge, lift to switch." />
          <div className={css.stack}>
            <Tile size="full" name="window-fill" alt="Fill the screen: two-finger swipe on a title bar." />
            <Tile size="full" name="window-half" alt="Half the screen: two-finger swipe on a title bar." />
            <Tile size="full" name="window-quarter" alt="A quarter of the screen: two-finger swipe on a title bar." />
            <Tile size="full" name="window-third" alt="A third of the screen: two-finger swipe on a title bar." />
          </div>
          <Tile name="window-to-next-display" alt="Next display: keep swiping, and the window crosses over." />
          <Tile name="magic-mouse" alt="Magic Mouse, too: slide the left side for brightness, the right side for volume." />
          <Tile size="full" name="double-tap-a-corner" alt="Double-tap a corner." />
          <Tile name="mission-control" alt="Mission Control: double-tap the top-left corner." />
          <Tile name="mute" alt="Mute: double-tap the top-right corner." />
          <Tile size="full" name="every-corner-action" alt="4 corners, any of these: mute, mute the mic, switch output, play or pause, next track, Mission Control, app windows, show desktop, Spotlight, screenshot, lock screen, sleep display, run a shortcut, open an app, open a link." />
          <Tile name="haptic-ticks" alt="Every step ticks, through the trackpad's haptics." />
          <Tile name="quarter-steps" alt="Quarter steps: hold Shift-Option while you slide." />
          <Tile name="pointer-stays-put" alt="The pointer stays put while you slide." />
          <Tile name="off-in-any-app" alt="Off in any app you choose." />
          <Tile size="full" name="costs-nothing" alt="0.0% CPU while idle, 11 MB of memory, and no network code: no analytics, no account." />
        </section>

        <section className={css.install}>
          <div>
            <h2 className={css.heading}>put it on<br />your Mac.</h2>
            <Download />
          </div>
          <div>
            <ol>
              <li><strong>Drag bezel to Applications.</strong> Download the DMG and open it.</li>
              <li><strong>Get past the first-launch block.</strong> This early build isn&apos;t notarized yet, so macOS stops it once. Open it, then go to System Settings → Privacy &amp; Security and click Open Anyway.</li>
              <li><strong>Allow Accessibility when bezel asks.</strong> macOS needs it before an app can change the volume or hold the pointer still.</li>
            </ol>
            <p>App switching, bottom-edge taps, window swipes and Magic Mouse are optional. Turn them on in Settings, under the small <strong>b</strong> in your menu bar.</p>
          </div>
        </section>
      </main>

      <footer className={css.footer}>
        <span>bezel by Apurva</span>
        <a href={repo}>Source and full guide</a>
        <a href={`${repo}/blob/main/LICENSE`}>MIT license</a>
      </footer>
    </>
  )
}
