/// What sliding along an edge does. Up and right go forward: louder, the next track, zoom in, redo.
public enum EdgeJob: Hashable, Sendable {
    case nothing
    /// Levels, from 0 to 100 %.
    case volume, brightness, keyboardLight, microphone
    /// One track per slide.
    case tracks
    /// macOS's own ⌘Tab, held while the finger slides.
    case apps
    /// The desktop, tab or full-screen app on each side.
    case desktops, tabs
    case zoom
    /// The arrow keys: seeking in a player, moving through text.
    case arrows
    /// Back and forth through an app's undo history.
    case undo
    /// Two shortcuts of the person's own, one for each direction. Nil until recorded.
    case keys(back: KeyCombo?, forward: KeyCombo?)

    /// Every job with nothing left to fill in, in the order a menu lists them.
    public static let ready: [EdgeJob] = [
        .volume, .brightness, .keyboardLight, .microphone, .tracks, .arrows, .apps, .desktops, .tabs, .zoom, .undo,
    ]

    public var isLevel: Bool {
        switch self {
        case .volume, .brightness, .keyboardLight, .microphone: true
        default: false
        }
    }

    /// Steps in the travel that would take a level from 0 to 100 %. A level moves in the system's
    /// sixteenths; a tab or an app wants more travel each, and a desktop more still.
    public var stepsPerRange: Int {
        switch self {
        case .volume, .brightness, .keyboardLight, .microphone, .arrows: 16
        case .undo: 12
        case .apps: 9
        case .tabs, .zoom, .keys: 8
        case .desktops: 4
        case .nothing, .tracks: 1
        }
    }

    /// Without a word per step: these need Accessibility, since macOS only takes them as key presses.
    public var needsKeys: Bool {
        switch self {
        case .nothing, .volume, .brightness, .keyboardLight, .microphone: false
        default: true
        }
    }
}

extension EdgeJob: RawRepresentable {
    public var rawValue: String {
        switch self {
        case .nothing: "nothing"
        case .volume: "volume"
        case .brightness: "brightness"
        case .keyboardLight: "keyboardLight"
        case .microphone: "microphone"
        case .tracks: "tracks"
        case .apps: "apps"
        case .desktops: "desktops"
        case .tabs: "tabs"
        case .zoom: "zoom"
        case .arrows: "arrows"
        case .undo: "undo"
        case .keys(let back, let forward): "keys:\(back?.rawValue ?? ""),\(forward?.rawValue ?? "")"
        }
    }

    public init?(rawValue: String) {
        if rawValue.hasPrefix("keys:") {
            let sides = rawValue.dropFirst(5).split(separator: ",", omittingEmptySubsequences: false).map(String.init)
            guard sides.count == 2 else { return nil }
            self = .keys(back: KeyCombo(rawValue: sides[0]), forward: KeyCombo(rawValue: sides[1]))
            return
        }
        guard let job = ([.nothing] + Self.ready).first(where: { $0.rawValue == rawValue }) else { return nil }
        self = job
    }
}
