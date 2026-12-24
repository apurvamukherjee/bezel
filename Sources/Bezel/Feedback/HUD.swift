import AppKit
import BezelCore

/// What Bezel shows on screen, in whichever style the person picked: a pill where macOS puts
/// its own, or a swell of the screen's edge beside the finger.
@MainActor
enum HUD {
    /// One thing to show: a level, or a few words.
    struct Content {
        var symbol: String
        /// 0…1, drawn as a bar.
        var level: Double?
        var text: String
        /// Under a finger that is still on the edge, so it stays until that lifts.
        var isHeld = false

        /// Words take longer to read than a bar. Even a held one ends, in case the lift is never seen.
        var visibleFor: TimeInterval { isHeld ? 10 : level == nil ? 1.8 : 1.2 }
    }

    /// How long a level stays once the finger has lifted.
    static let afterLift: TimeInterval = 0.8
    private static var isHeld = false

    /// A level as it moves. `display` is the one being changed, when it is a display.
    static func level(_ level: Double, of job: EdgeJob, at edge: Edge, on display: CGDirectDisplayID?, held: Bool) {
        let dimmed = level < 0
        // Past zero the bar shows how much light the dimming leaves.
        let shown = dimmed ? 1 - level / Display.floor : level
        let percent = "\(Int((shown * 100).rounded())) %"
        show(Content(symbol: symbol(for: job, level: level), level: min(max(shown, 0), 1), text: dimmed ? "Dim" : percent, isHeld: held),
             at: edge, on: screen(display))
    }

    /// The finger lifted, or was cut off by the trackpad stopping.
    static func letGo() {
        guard isHeld else { return }
        isHeld = false
        switch PlanStore.shared.settings.levelDisplay {
        case .system: LevelHUD.shared.letGo()
        case .edge: EdgeHUD.shared.letGo()
        }
    }

    /// A few words about something that otherwise leaves no trace, such as the sound output just picked.
    static func message(_ text: String, symbol: String) {
        show(Content(symbol: symbol, text: text), at: .top, on: screen(nil))
        // The panels take no focus, so VoiceOver has to be told.
        NSAccessibility.post(element: NSApp as Any, notification: .announcementRequested, userInfo: [
            .announcement: text, .priority: NSAccessibilityPriorityLevel.medium.rawValue,
        ])
    }

    /// Something that happened under the finger, such as a new track.
    static func symbol(_ symbol: String, name: String, at edge: Edge) {
        show(Content(symbol: symbol, text: name), at: edge, on: screen(nil))
    }

    private static func show(_ content: Content, at edge: Edge, on screen: NSScreen?) {
        guard let screen = screen ?? NSScreen.main else { return }
        isHeld = content.isHeld
        switch PlanStore.shared.settings.levelDisplay {
        case .system: LevelHUD.shared.show(content, on: screen)
        case .edge: EdgeHUD.shared.show(content, at: edge, on: screen)
        }
    }

    /// The given display's screen, or the one with the pointer.
    private static func screen(_ display: CGDirectDisplayID?) -> NSScreen? {
        if let display {
            return NSScreen.screens.first {
                ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value == display
            }
        }
        return NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) }
    }

    private static func symbol(for job: EdgeJob, level: Double) -> String {
        switch job {
        case .volume: level <= 0 ? "speaker.slash.fill" : "speaker.wave.3.fill"
        case .microphone: level <= 0 ? "mic.slash.fill" : "mic.fill"
        case .brightness: level < 0 ? "moon.fill" : level < 0.4 ? "sun.min.fill" : "sun.max.fill"
        case .keyboardLight: level < 0.4 ? "light.min" : "light.max"
        default: "circle"
        }
    }
}

extension HUD.Content {
    /// The symbol, with as much of it lit as the level says, for the symbols that can.
    @MainActor func image(_ configuration: NSImage.SymbolConfiguration) -> NSImage? {
        let image = if let level {
            NSImage(systemSymbolName: symbol, variableValue: level, accessibilityDescription: nil)
        } else {
            NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        }
        return image?.withSymbolConfiguration(configuration)
    }
}

/// Takes a panel off screen a moment after it was last shown.
@MainActor
final class Fade {
    private var work: DispatchWorkItem?

    func after(_ delay: TimeInterval, _ hide: @escaping @MainActor () -> Void) {
        work?.cancel()
        let work = DispatchWorkItem { MainActor.assumeIsolated(hide) }
        self.work = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }
}

extension NSPanel {
    /// A panel that floats over everything, full-screen apps included, and never takes a click or the focus.
    static func overlay(level: NSWindow.Level) -> NSPanel {
        let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        panel.level = level
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        // Each overlay brings its own motion; macOS would fade the panel in on top of it.
        panel.animationBehavior = .none
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        return panel
    }
}
