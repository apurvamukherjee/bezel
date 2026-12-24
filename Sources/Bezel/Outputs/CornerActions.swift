import AppKit
import BezelCore

extension CornerJob {
    /// Does it, on the main thread. Anything that leaves no trace on screen says what it did.
    @MainActor func perform() {
        guard !isUnfinished else {
            HUD.message(action.missing, symbol: "questionmark.circle")
            return
        }
        switch action {
        case .off: break
        case .mute: SystemKey.mute.post()
        case .muteMic: Microphone.toggleMute()
        case .switchOutput: SoundOutput.switchToNext()
        case .playPause: SystemKey.play.post()
        case .nextTrack: SystemKey.next.post()
        case .previousTrack: SystemKey.previous.post()
        case .missionControl: Dock.send("com.apple.expose.awake")
        case .appWindows: Dock.send("com.apple.expose.front.awake")
        case .showDesktop: Dock.send("com.apple.showdesktop.awake")
        case .spotlight: Keyboard.press(KeyCombo(49, .command))
        case .emoji: Keyboard.press(KeyCombo(49, [.control, .command]))
        case .fillWindow: WindowSnapper.shared.snapFront(to: .fill)
        case .leftHalf: WindowSnapper.shared.snapFront(to: .left)
        case .rightHalf: WindowSnapper.shared.snapFront(to: .right)
        case .screenshot: open(URL(fileURLWithPath: "/System/Applications/Utilities/Screenshot.app"))
        case .copyArea: Keyboard.press(KeyCombo(21, [.control, .shift, .command]))
        case .keepAwake: KeepAwake.toggle()
        case .darkMode: Appearance.toggle()
        case .lockScreen: Session.lock()
        case .sleepDisplay: run("/usr/bin/pmset", ["displaysleepnow"])
        case .keys: if let combo = KeyCombo(rawValue: target) { Keyboard.press(combo) }
        case .shortcut: run("/usr/bin/shortcuts", ["run", target])
        case .openApp: openApp()
        case .openLink: if let url = AppContext.link(from: target) { open(url) }
        }
        if action.needsKeys { Permissions.explain() }
    }

    private func open(_ url: URL) { NSWorkspace.shared.open(url) }

    @MainActor private func openApp() {
        guard FileManager.default.fileExists(atPath: target) else {
            HUD.message("That app has moved", symbol: "questionmark.app")
            return
        }
        NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: target), configuration: .init()) { _, error in
            if let error { Log.actions.error("open app: \(error.localizedDescription, privacy: .public)") }
        }
    }

    private func run(_ path: String, _ arguments: [String]) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        do {
            try process.run()
        } catch {
            Log.actions.error("\(path, privacy: .public) failed: \(error.localizedDescription, privacy: .public)")
        }
    }
}

extension CornerAction {
    /// Works by pressing keys or moving windows, which macOS ignores without Accessibility.
    var needsKeys: Bool {
        switch self {
        case .mute, .playPause, .nextTrack, .previousTrack, .spotlight, .emoji, .fillWindow, .leftHalf, .rightHalf, .copyArea, .keys: true
        default: false
        }
    }

    /// Said when the action is performed before it was told what to act on.
    fileprivate var missing: String {
        switch self {
        case .keys: "Record the keys in Settings"
        case .shortcut: "Name a shortcut in Settings"
        case .openApp: "Choose an app in Settings"
        case .openLink: "Add a link in Settings"
        default: ""
        }
    }
}

/// The Dock's own notifications, the ones its gestures and hot corners send.
private enum Dock {
    private static let sendNotification: (@convention(c) (CFString, Int32) -> Void)? = {
        guard let handle = dlopen("/System/Library/Frameworks/ApplicationServices.framework/ApplicationServices", RTLD_LAZY),
              let symbol = dlsym(handle, "CoreDockSendNotification") else { return nil }
        return unsafeBitCast(symbol, to: (@convention(c) (CFString, Int32) -> Void).self)
    }()

    static func send(_ name: String) { sendNotification?(name as CFString, 0) }
}

private enum Session {
    private static let lockNow: (@convention(c) () -> Void)? = {
        guard let handle = dlopen("/System/Library/PrivateFrameworks/login.framework/Versions/Current/login", RTLD_LAZY),
              let symbol = dlsym(handle, "SACLockScreenImmediate") else { return nil }
        return unsafeBitCast(symbol, to: (@convention(c) () -> Void).self)
    }()

    static func lock() { lockNow?() }
}
