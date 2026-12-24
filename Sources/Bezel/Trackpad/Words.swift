import BezelCore
import Carbon.HIToolbox

/// The names and symbols people see, kept in one place so a job is called the same in the
/// menu, in Settings and on the drawing.
extension EdgeJob {
    var title: String {
        switch self {
        case .nothing: "Nothing"
        case .volume: "Volume"
        case .brightness: "Brightness"
        case .keyboardLight: "Keyboard light"
        case .microphone: "Microphone level"
        case .tracks: "Change track"
        case .arrows: "Arrow keys"
        case .apps: "Switch apps"
        case .desktops: "Switch desktops"
        case .tabs: "Switch tabs"
        case .zoom: "Zoom"
        case .undo: "Undo and redo"
        case .keys: "Your own keys"
        }
    }

    /// Short enough for the drawing.
    var label: String {
        switch self {
        case .microphone: "Microphone"
        case .tracks: "Tracks"
        case .arrows: "Arrows"
        case .apps: "Apps"
        case .desktops: "Desktops"
        case .tabs: "Tabs"
        case .undo: "Undo"
        case .keys(let back, let forward): [back, forward].compactMap { $0?.display }.joined(separator: "  ")
        default: title
        }
    }

    var symbol: String {
        switch self {
        case .nothing: "circle.slash"
        case .volume: "speaker.wave.2.fill"
        case .brightness: "sun.max.fill"
        case .keyboardLight: "light.max"
        case .microphone: "mic.fill"
        case .tracks: "forward.end.fill"
        case .arrows: "arrow.left.arrow.right"
        case .apps: "rectangle.stack.fill"
        case .desktops: "macwindow.on.rectangle"
        case .tabs: "square.on.square"
        case .zoom: "plus.magnifyingglass"
        case .undo: "arrow.uturn.backward"
        case .keys: "command"
        }
    }

    /// What it is like to use, under the picker.
    var detail: String {
        switch self {
        case .nothing: "This edge is left alone."
        case .volume: "In the same 16 steps as the keys."
        case .brightness: "Of the screen under the pointer, other monitors included."
        case .keyboardLight: "The light behind the keys."
        case .microphone: "How loud others hear you."
        case .tracks: "One slide, one track, in whatever is playing."
        case .arrows: "Seeks in a player, moves through text."
        case .apps: "Steps through the app switcher. Lift to switch; slide back to stay put."
        case .desktops: "To the desktop or full-screen app on each side."
        case .tabs: "In browsers, Finder, Terminal and most apps with tabs."
        case .zoom: "The same as ⌘+ and ⌘−."
        case .undo: "Slide back through what you did, and forward again."
        case .keys: "Two shortcuts, one for each direction."
        }
    }

    /// For the menus: the jobs in families, with a line between them.
    static let families: [[EdgeJob]] = [
        [.volume, .brightness, .keyboardLight, .microphone], [.tracks, .arrows], [.apps, .desktops, .tabs], [.zoom, .undo],
    ]

    var isKeys: Bool { if case .keys = self { true } else { false } }
}

extension CornerAction {
    var title: String {
        switch self {
        case .off: "Nothing"
        case .mute: "Mute"
        case .muteMic: "Mute microphone"
        case .switchOutput: "Switch sound output"
        case .playPause: "Play or pause"
        case .nextTrack: "Next track"
        case .previousTrack: "Previous track"
        case .missionControl: "Mission Control"
        case .appWindows: "App windows"
        case .showDesktop: "Show desktop"
        case .spotlight: "Spotlight"
        case .emoji: "Emoji & Symbols"
        case .fillWindow: "Fill the screen"
        case .leftHalf: "Left half"
        case .rightHalf: "Right half"
        case .screenshot: "Screenshot"
        case .copyArea: "Copy part of the screen"
        case .keepAwake: "Keep this Mac awake"
        case .darkMode: "Light or Dark"
        case .lockScreen: "Lock screen"
        case .sleepDisplay: "Sleep display"
        case .keys: "Press keys"
        case .shortcut: "Run a shortcut"
        case .openApp: "Open an app"
        case .openLink: "Open a link"
        }
    }

    var symbol: String {
        switch self {
        case .off: "circle.slash"
        case .mute: "speaker.slash.fill"
        case .muteMic: "mic.slash.fill"
        case .switchOutput: "hifispeaker.fill"
        case .playPause: "playpause.fill"
        case .nextTrack: "forward.end.fill"
        case .previousTrack: "backward.end.fill"
        case .missionControl: "rectangle.3.group.fill"
        case .appWindows: "macwindow.on.rectangle"
        case .showDesktop: "menubar.dock.rectangle"
        case .spotlight: "magnifyingglass"
        case .emoji: "face.smiling"
        case .fillWindow: "rectangle.fill"
        case .leftHalf: "rectangle.lefthalf.filled"
        case .rightHalf: "rectangle.righthalf.filled"
        case .screenshot: "camera.viewfinder"
        case .copyArea: "rectangle.dashed"
        case .keepAwake: "cup.and.saucer.fill"
        case .darkMode: "circle.lefthalf.filled"
        case .lockScreen: "lock.fill"
        case .sleepDisplay: "display"
        case .keys: "command"
        case .shortcut: "square.2.layers.3d.fill"
        case .openApp: "app.fill"
        case .openLink: "link"
        }
    }

    static let families: [(name: String, actions: [CornerAction])] = [
        ("Sound", [.mute, .muteMic, .switchOutput, .playPause, .nextTrack, .previousTrack]),
        ("Desktop", [.missionControl, .appWindows, .showDesktop, .spotlight, .emoji]),
        ("Window in front", [.fillWindow, .leftHalf, .rightHalf]),
        ("Mac", [.screenshot, .copyArea, .keepAwake, .darkMode, .lockScreen, .sleepDisplay]),
        ("Your own", [.keys, .shortcut, .openApp, .openLink]),
    ]
}

extension Edge {
    var title: String {
        switch self {
        case .left: "Left edge"
        case .right: "Right edge"
        case .top: "Top edge"
        case .bottom: "Bottom edge"
        }
    }

    /// Which way is forward along it.
    var forward: String { isVertical ? "up" : "right" }
    var back: String { isVertical ? "down" : "left" }
}

extension Corner {
    var title: String {
        switch self {
        case .topLeft: "Top left corner"
        case .topRight: "Top right corner"
        case .bottomLeft: "Bottom left corner"
        case .bottomRight: "Bottom right corner"
        }
    }
}

extension KeyCombo {
    /// As menus write it, with the letter this keyboard prints on the key.
    var display: String { modifiers.symbols + (specialKeyName ?? Self.letter(on: key)) }

    private static func letter(on key: UInt16) -> String {
        guard let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
              let pointer = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return "Key \(key)" }
        let data = Unmanaged<CFData>.fromOpaque(pointer).takeUnretainedValue() as Data
        var dead = UInt32(0)
        var length = 0
        var characters = [UniChar](repeating: 0, count: 4)
        let status = data.withUnsafeBytes { bytes -> OSStatus in
            guard let layout = bytes.bindMemory(to: UCKeyboardLayout.self).baseAddress else { return OSStatus(paramErr) }
            return UCKeyTranslate(layout, key, UInt16(kUCKeyActionDisplay), 0, UInt32(LMGetKbdType()),
                                  OptionBits(kUCKeyTranslateNoDeadKeysBit), &dead, characters.count, &length, &characters)
        }
        guard status == noErr, length > 0 else { return "Key \(key)" }
        return String(utf16CodeUnits: characters, count: length).uppercased()
    }
}
