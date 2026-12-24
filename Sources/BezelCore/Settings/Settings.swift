import Foundation

public enum HapticStrength: Int, CaseIterable, Sendable {
    case off, light, medium, strong
}

public enum RequiredModifier: Int, CaseIterable, Sendable {
    case none, fn, option
}

/// Who draws the level while a finger slides.
public enum LevelDisplay: Int, CaseIterable, Sendable {
    /// macOS, exactly as for the keys on the keyboard.
    case system
    /// Bezel, growing out of the screen's own edge beside the finger.
    case edge
}

/// How the edges behave while one app is in front, where that differs from everywhere else.
public struct AppRule: Sendable, Equatable {
    /// Leave every edge and corner alone.
    public var rests: Bool
    /// Only the edges that differ.
    public var jobs: [Edge: EdgeJob]

    public init(rests: Bool = false, jobs: [Edge: EdgeJob] = [:]) {
        self.rests = rests
        self.jobs = jobs
    }
}

/// Every preference, read from the defaults database in one go. Pure: what the
/// edges do with an app in front is `Plan`'s to say.
public struct Settings: Sendable, Equatable {
    public var enabled = true
    public var jobs: [Edge: EdgeJob] = [.right: .volume, .left: .brightness, .top: .keyboardLight, .bottom: .tracks]
    /// Edges whose slides go the other way.
    public var reversed: EdgeSet = []
    public var bandWidth = 6.0
    public var sensitivity = 1.0
    public var activeArea = ActiveArea.all
    public var activeFromTop = false
    public var requiredModifier = RequiredModifier.none
    public var palmRejection = true
    public var haptics = HapticStrength.medium
    public var levelDisplay = LevelDisplay.system
    public var preciseSliding = false
    public var pointerHold = true
    public var bottomTaps = false
    public var doubleTaps: [Corner: CornerJob] = [
        .topLeft: CornerJob(.missionControl), .topRight: CornerJob(.mute), .bottomLeft: CornerJob(.off), .bottomRight: CornerJob(.off),
    ]
    public var holds: [Corner: CornerJob] = [
        .topLeft: CornerJob(.off), .topRight: CornerJob(.off), .bottomLeft: CornerJob(.off), .bottomRight: CornerJob(.off),
    ]
    public var magicMouse = false
    public var windowGestures = false
    /// The top edge takes the job that suits a browser, a design app or a player.
    public var followsApps = true
    public var pauseInGames = true
    public var apps: [String: AppRule] = [:]

    public init() {}
}

// MARK: - The defaults database

extension Settings {
    public enum Key: String, CaseIterable, Sendable {
        case enabled, jobLeft, jobRight, jobTop, jobBottom, reversedEdges, bandWidth, sensitivity
        case activeArea, activeFromTop, requiredModifier, palmRejection, haptics, levelDisplay, preciseSliding
        case pointerHold, bottomTaps, magicMouse, windowGestures
        case appEdges, pauseInGames, appRules
        case cornerTopLeft, cornerTopRight, cornerBottomLeft, cornerBottomRight
        case targetTopLeft, targetTopRight, targetBottomLeft, targetBottomRight
        case holdTopLeft, holdTopRight, holdBottomLeft, holdBottomRight
        case holdTargetTopLeft, holdTargetTopRight, holdTargetBottomLeft, holdTargetBottomRight
    }

    public static func jobKey(_ edge: Edge) -> Key {
        switch edge {
        case .left: .jobLeft
        case .right: .jobRight
        case .top: .jobTop
        case .bottom: .jobBottom
        }
    }

    /// The keys of a corner's action and of what it acts on.
    public static func cornerKeys(_ corner: Corner, held: Bool) -> (action: Key, target: Key) {
        switch (corner, held) {
        case (.topLeft, false): (.cornerTopLeft, .targetTopLeft)
        case (.topRight, false): (.cornerTopRight, .targetTopRight)
        case (.bottomLeft, false): (.cornerBottomLeft, .targetBottomLeft)
        case (.bottomRight, false): (.cornerBottomRight, .targetBottomRight)
        case (.topLeft, true): (.holdTopLeft, .holdTargetTopLeft)
        case (.topRight, true): (.holdTopRight, .holdTargetTopRight)
        case (.bottomLeft, true): (.holdBottomLeft, .holdTargetBottomLeft)
        case (.bottomRight, true): (.holdBottomRight, .holdTargetBottomRight)
        }
    }

    /// These settings as the defaults database holds them. Those of `Settings()` are what a missing key reads as.
    public var values: [String: Any] {
        var values: [Key: Any] = [
            .enabled: enabled, .reversedEdges: Int(reversed.rawValue), .bandWidth: bandWidth, .sensitivity: sensitivity,
            .activeArea: activeArea.rawValue, .activeFromTop: activeFromTop,
            .requiredModifier: requiredModifier.rawValue, .palmRejection: palmRejection,
            .haptics: haptics.rawValue, .levelDisplay: levelDisplay.rawValue, .preciseSliding: preciseSliding,
            .pointerHold: pointerHold, .bottomTaps: bottomTaps, .magicMouse: magicMouse,
            .windowGestures: windowGestures, .appEdges: followsApps, .pauseInGames: pauseInGames,
            .appRules: apps.mapValues(\.value),
        ]
        for edge in Edge.allCases { values[Self.jobKey(edge)] = (jobs[edge] ?? .nothing).rawValue }
        for corner in Corner.allCases {
            for (held, job) in [(false, doubleTaps[corner]), (true, holds[corner])] {
                let keys = Self.cornerKeys(corner, held: held)
                values[keys.action] = (job?.action ?? .off).rawValue
                values[keys.target] = job?.target ?? ""
            }
        }
        return Dictionary(uniqueKeysWithValues: values.map { ($0.key.rawValue, $0.value) })
    }

    /// Reads settings through `value`. Anything missing, mistyped or out of range reads as its default,
    /// so a hand-edited or damaged preferences file can't stop the edges working.
    public init(_ value: (Key) -> Any?) {
        self.init()
        func read<T>(_ key: Key, into field: inout T) { if let found = value(key) as? T { field = found } }
        func pick<T: RawRepresentable>(_ key: Key, into field: inout T) {
            if let raw = value(key) as? T.RawValue, let found = T(rawValue: raw) { field = found }
        }
        read(.enabled, into: &enabled)
        for edge in Edge.allCases {
            if let raw = value(Self.jobKey(edge)) as? String, let job = EdgeJob(rawValue: raw) { jobs[edge] = job }
        }
        if let bits = value(.reversedEdges) as? Int { reversed = EdgeSet(rawValue: UInt8(truncatingIfNeeded: bits)).intersection(.all) }
        read(.bandWidth, into: &bandWidth)
        read(.sensitivity, into: &sensitivity)
        bandWidth = min(max(bandWidth, 3), 12)
        sensitivity = min(max(sensitivity, 0.5), 2)
        pick(.activeArea, into: &activeArea)
        read(.activeFromTop, into: &activeFromTop)
        pick(.requiredModifier, into: &requiredModifier)
        read(.palmRejection, into: &palmRejection)
        pick(.haptics, into: &haptics)
        pick(.levelDisplay, into: &levelDisplay)
        read(.preciseSliding, into: &preciseSliding)
        read(.pointerHold, into: &pointerHold)
        read(.bottomTaps, into: &bottomTaps)
        read(.magicMouse, into: &magicMouse)
        read(.windowGestures, into: &windowGestures)
        read(.appEdges, into: &followsApps)
        read(.pauseInGames, into: &pauseInGames)
        apps = (value(.appRules) as? [String: Any] ?? [:]).compactMapValues(AppRule.init(value:))
        for corner in Corner.allCases {
            doubleTaps[corner] = Self.cornerJob(corner, held: false, value) ?? doubleTaps[corner]
            holds[corner] = Self.cornerJob(corner, held: true, value) ?? holds[corner]
        }
    }

    private static func cornerJob(_ corner: Corner, held: Bool, _ value: (Key) -> Any?) -> CornerJob? {
        let keys = cornerKeys(corner, held: held)
        guard let raw = value(keys.action) as? String, let action = CornerAction(rawValue: raw) else { return nil }
        return CornerJob(action, target: value(keys.target) as? String ?? "")
    }
}

extension AppRule {
    /// As the defaults database holds it: `["rests": "yes", "top": "tabs"]`.
    public var value: [String: String] {
        var value = Dictionary(uniqueKeysWithValues: jobs.map { (Self.name($0.key), $0.value.rawValue) })
        if rests { value["rests"] = "yes" }
        return value
    }

    init?(value: Any) {
        guard let value = value as? [String: String] else { return nil }
        self.init(rests: value["rests"] == "yes")
        for edge in Edge.allCases { jobs[edge] = value[Self.name(edge)].flatMap(EdgeJob.init) }
    }

    private static func name(_ edge: Edge) -> String {
        switch edge {
        case .left: "left"
        case .right: "right"
        case .top: "top"
        case .bottom: "bottom"
        }
    }
}
