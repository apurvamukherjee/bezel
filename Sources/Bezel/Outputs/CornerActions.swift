import AppKit
import BezelCore

extension CornerJob {
    /// Does it, on the main thread. Anything that leaves no trace on screen says what it did.
    @MainActor func perform() {
        guard !isUnfinished else {
            HUD.message(action.missing, symbol: "questionmark.circle")
            return
        }
        Self.work[action]?(target)
        if action.needsKeys { Permissions.explain() }
    }

    /// What each action does, given what it was told to act on.
    @MainActor private static let work: [CornerAction: @MainActor (String) -> Void] = [
        .mute: { _ in SystemKey.mute.post() },
        .muteMic: { _ in Microphone.toggleMute() },
        .switchOutput: { _ in SoundOutput.switchToNext() },
        .playPause: { _ in SystemKey.play.post() },
        .nextTrack: { _ in SystemKey.next.post() },
        .previousTrack: { _ in SystemKey.previous.post() },
        .missionControl: { _ in Dock.send("com.apple.expose.awake") },
        .appWindows: { _ in Dock.send("com.apple.expose.front.awake") },
        .showDesktop: { _ in Dock.send("com.apple.showdesktop.awake") },
        // Someone who moved Spotlight's shortcut gets whatever they put on ⌘Space.
        .spotlight: { _ in Keyboard.press(KeyCombo(49, .command)) },
        .emoji: { _ in Keyboard.press(KeyCombo(49, [.control, .command])) },
        .fillWindow: { _ in WindowSnapper.shared.snapFront(to: .fill) },
        .leftHalf: { _ in WindowSnapper.shared.snapFront(to: .left) },
        .rightHalf: { _ in WindowSnapper.shared.snapFront(to: .right) },
        .screenshot: { _ in openApp("/System/Applications/Utilities/Screenshot.app") },
        .copyArea: { _ in Keyboard.press(KeyCombo(21, [.control, .shift, .command])) },
        .keepAwake: { _ in KeepAwake.toggle() },
        .darkMode: { _ in Appearance.toggle() },
        .lockScreen: { _ in Session.lock() },
        .sleepDisplay: { _ in run("/usr/bin/pmset", ["displaysleepnow"]) },
        .keys: { if let combo = KeyCombo(rawValue: $0) { Keyboard.press(combo) } },
        .shortcut: { run("/usr/bin/shortcuts", ["run", $0]) },
        .openApp: { openApp($0) },
        .openLink: { if let url = AppContext.link(from: $0) { NSWorkspace.shared.open(url) } },
    ]

    @MainActor private static func openApp(_ path: String) {
        guard FileManager.default.fileExists(atPath: path) else {
            HUD.message("That app has moved", symbol: "questionmark.app")
            return
        }
        NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: path), configuration: .init()) { _, error in
            if let error { Log.actions.error("open app: \(error.localizedDescription, privacy: .public)") }
        }
    }

    private static func run(_ path: String, _ arguments: [String]) {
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
