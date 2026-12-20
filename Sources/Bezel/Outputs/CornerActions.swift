import AppKit
import BezelCore
import CoreAudio

extension CornerAction {
    var title: String {
        switch self {
        case .off: "Nothing"
        case .mute: "Mute"
        case .muteMic: "Mute microphone"
        case .switchOutput: "Switch sound output"
        case .playPause: "Play or pause"
        case .nextTrack: "Next track"
        case .missionControl: "Mission Control"
        case .appWindows: "App windows"
        case .showDesktop: "Show desktop"
        case .spotlight: "Spotlight"
        case .screenshot: "Screenshot"
        case .lockScreen: "Lock screen"
        case .sleepDisplay: "Sleep display"
        case .shortcut: "Run a shortcut"
        case .openApp: "Open an app"
        case .openLink: "Open a link"
        }
    }

    @MainActor func perform(target: String?) {
        switch self {
        case .off: break
        case .mute: SystemKey.mute.post()
        case .muteMic: Microphone.toggleMute()
        case .switchOutput: OutputDevices.switchToNext()
        case .playPause: SystemKey.play.post()
        case .nextTrack: SystemKey.next.post()
        case .missionControl: Dock.send("com.apple.expose.awake")
        case .appWindows: Dock.send("com.apple.expose.front.awake")
        case .showDesktop: Dock.send("com.apple.showdesktop.awake")
        case .spotlight: Keyboard.press(49, flags: .maskCommand)
        case .screenshot:
            NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/Utilities/Screenshot.app"))
        case .lockScreen: Session.lock()
        case .sleepDisplay: run("/usr/bin/pmset", ["displaysleepnow"])
        case .shortcut, .openApp, .openLink:
            if let target, !target.isEmpty { open(target) }
        }
    }

    /// The actions that need a name, an app or a link to act on.
    @MainActor private func open(_ target: String) {
        switch self {
        case .shortcut:
            run("/usr/bin/shortcuts", ["run", target])
        case .openApp:
            NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: target), configuration: .init()) { _, error in
                if let error { Log.actions.error("open app: \(error.localizedDescription, privacy: .public)") }
            }
        case .openLink:
            if let url = AppContext.link(from: target) { NSWorkspace.shared.open(url) }
        default:
            break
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

enum Keyboard {
    // shortcut: Spotlight is posted as ⌘Space; someone who moved Spotlight's shortcut gets ⌘Space instead.
    /// Keys go out in order on one queue, so a touch thread never waits on them.
    private static let queue = DispatchQueue(label: "bezel.shortcuts", qos: .userInteractive)

    static func press(_ key: CGKeyCode, flags: CGEventFlags) {
        post(key, down: true, flags: flags)
        post(key, down: false, flags: flags)
    }

    /// One key going down or up, for keys held across several presses, such as ⌘ for ⌘Tab.
    static func post(_ key: CGKeyCode, down: Bool, flags: CGEventFlags) {
        queue.async {
            let event = CGEvent(keyboardEventSource: nil, virtualKey: key, keyDown: down)
            event?.flags = flags
            event?.post(tap: .cghidEventTap)
        }
    }
}

enum Microphone {
    static func toggleMute() {
        var device = AudioObjectID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioObjectID>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultInputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &device) == noErr
        else { return }
        address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyMute,
            mScope: kAudioDevicePropertyScopeInput,
            mElement: kAudioObjectPropertyElementMain
        )
        var muted = UInt32(0)
        size = UInt32(MemoryLayout<UInt32>.size)
        guard AudioObjectGetPropertyData(device, &address, 0, nil, &size, &muted) == noErr else {
            Log.actions.notice("the microphone has no mute switch")
            return
        }
        var toggled: UInt32 = muted == 0 ? 1 : 0
        AudioObjectSetPropertyData(device, &address, 0, nil, size, &toggled)
    }
}
