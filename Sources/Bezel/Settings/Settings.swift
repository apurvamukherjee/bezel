import BezelCore
import Foundation
import os

enum HapticStrength: Int, CaseIterable, Sendable {
    case off, light, medium, strong
}

enum RequiredModifier: Int, CaseIterable, Sendable {
    case none, fn, option
}

enum CornerAction: String, CaseIterable, Sendable {
    case off, mute, muteMic, switchOutput, playPause, nextTrack, missionControl, appWindows, showDesktop
    case spotlight, screenshot, lockScreen, sleepDisplay, shortcut, openApp, openLink
}

/// What each edge controls.
enum Control: Sendable {
    case volume, brightness, backlight, media
    /// The bottom edge as an app switcher: macOS's own ⌘Tab, held while the finger slides.
    case apps
    /// The top edge's per-app jobs, sent as the app's own shortcuts.
    case tabs, zoom, seek
}

/// Every preference, read from `UserDefaults` in one go. The touch thread reads
/// a snapshot once per touch-down, never per frame.
struct Settings: Sendable, Equatable {
    var enabled = true
    var edges: EdgeSet = .all
    var swapSides = false
    var bandWidth = 6.0
    var sensitivity = 1.0
    var activeArea = ActiveArea.all
    var activeFromTop = false
    var requiredModifier = RequiredModifier.none
    var palmRejection = true
    var haptics = HapticStrength.medium
    var preciseSliding = false
    var pointerHold = true
    var reverseSwipe = false
    var bottomTaps = false
    var bottomApps = false
    var corners: [Corner: CornerAction] = [.topLeft: .missionControl, .topRight: .mute, .bottomLeft: .off, .bottomRight: .off]
    /// The shortcut name, app path or link a corner's action needs.
    var cornerTargets: [Corner: String] = [:]
    var magicMouse = false
    var windowGestures = false
    var appEdges = true
    var pauseInGames = true
    /// Bundle ids of apps in which every edge and corner is left alone.
    var excludedApps: Set<String> = []

    /// `app` is the bundle id in front, when the top edge should follow it.
    func control(for edge: Edge, app: String? = nil) -> Control {
        switch edge {
        case .right: swapSides ? .brightness : .volume
        case .left: swapSides ? .volume : .brightness
        case .top:
            switch AppContext.topEdge(for: appEdges ? app : nil) {
            case .backlight: .backlight
            case .tabs: .tabs
            case .zoom: .zoom
            case .seek: .seek
            }
        case .bottom: bottomApps ? .apps : .media
        }
    }

    /// A mouse has only its two sides: its top and bottom are where the hand holds it.
    func layout(surface: Vec2, mouse: Bool = false) -> Layout {
        if mouse {
            return Layout(surface: surface, band: bandWidth, slideEdges: edges.intersection([.left, .right]), corners: [])
        }
        var active = CornerSet()
        for (corner, action) in corners where action != .off { active.insert(CornerSet(corner)) }
        return Layout(
            surface: surface,
            band: bandWidth,
            slideEdges: edges,
            tapEdges: bottomTaps && edges.contains(.bottom) ? [.bottom] : [],
            corners: active,
            activeArea: activeArea,
            activeFromTop: activeFromTop
        )
    }
}

extension Settings {
    enum Key: String, CaseIterable {
        case enabled, edgeLeft, edgeRight, edgeTop, edgeBottom, swapSides, bandWidth, sensitivity
        case activeArea, activeFromTop, requiredModifier, palmRejection, haptics, preciseSliding
        case pointerHold, reverseSwipe, bottomTaps, bottomApps, magicMouse, windowGestures
        case appEdges, pauseInGames, excludedApps
        case cornerTopLeft, cornerTopRight, cornerBottomLeft, cornerBottomRight
        case targetTopLeft, targetTopRight, targetBottomLeft, targetBottomRight
    }

    static func cornerKey(_ corner: Corner) -> Key {
        switch corner {
        case .topLeft: .cornerTopLeft
        case .topRight: .cornerTopRight
        case .bottomLeft: .cornerBottomLeft
        case .bottomRight: .cornerBottomRight
        }
    }

    static func targetKey(_ corner: Corner) -> Key {
        switch corner {
        case .topLeft: .targetTopLeft
        case .topRight: .targetTopRight
        case .bottomLeft: .targetBottomLeft
        case .bottomRight: .targetBottomRight
        }
    }

    static func edgeKey(_ edge: Edge) -> Key {
        switch edge {
        case .left: .edgeLeft
        case .right: .edgeRight
        case .top: .edgeTop
        case .bottom: .edgeBottom
        }
    }

    /// The defaults written into `UserDefaults.register`, so a missing key reads as its default.
    static var registrationDefaults: [String: Any] {
        let base = Settings()
        var values: [String: Any] = [
            Key.enabled.rawValue: base.enabled, Key.swapSides.rawValue: base.swapSides,
            Key.bandWidth.rawValue: base.bandWidth, Key.sensitivity.rawValue: base.sensitivity,
            Key.activeArea.rawValue: base.activeArea.rawValue, Key.activeFromTop.rawValue: base.activeFromTop,
            Key.requiredModifier.rawValue: base.requiredModifier.rawValue, Key.palmRejection.rawValue: base.palmRejection,
            Key.haptics.rawValue: base.haptics.rawValue, Key.preciseSliding.rawValue: base.preciseSliding,
            Key.pointerHold.rawValue: base.pointerHold, Key.reverseSwipe.rawValue: base.reverseSwipe,
            Key.bottomTaps.rawValue: base.bottomTaps, Key.bottomApps.rawValue: base.bottomApps,
            Key.magicMouse.rawValue: base.magicMouse,
            Key.windowGestures.rawValue: base.windowGestures,
            Key.appEdges.rawValue: base.appEdges, Key.pauseInGames.rawValue: base.pauseInGames,
            Key.excludedApps.rawValue: [String](),
        ]
        for edge in Edge.allCases { values[edgeKey(edge).rawValue] = true }
        for (corner, action) in base.corners { values[cornerKey(corner).rawValue] = action.rawValue }
        return values
    }

    init(_ defaults: UserDefaults) {
        enabled = defaults.bool(forKey: Key.enabled.rawValue)
        edges = EdgeSet(Edge.allCases.filter { defaults.bool(forKey: Self.edgeKey($0).rawValue) }.map(EdgeSet.init))
        swapSides = defaults.bool(forKey: Key.swapSides.rawValue)
        bandWidth = min(max(defaults.double(forKey: Key.bandWidth.rawValue), 3), 12)
        sensitivity = min(max(defaults.double(forKey: Key.sensitivity.rawValue), 0.5), 2)
        activeArea = ActiveArea(rawValue: defaults.integer(forKey: Key.activeArea.rawValue)) ?? .all
        activeFromTop = defaults.bool(forKey: Key.activeFromTop.rawValue)
        requiredModifier = RequiredModifier(rawValue: defaults.integer(forKey: Key.requiredModifier.rawValue)) ?? .none
        palmRejection = defaults.bool(forKey: Key.palmRejection.rawValue)
        haptics = HapticStrength(rawValue: defaults.integer(forKey: Key.haptics.rawValue)) ?? .medium
        preciseSliding = defaults.bool(forKey: Key.preciseSliding.rawValue)
        pointerHold = defaults.bool(forKey: Key.pointerHold.rawValue)
        reverseSwipe = defaults.bool(forKey: Key.reverseSwipe.rawValue)
        bottomTaps = defaults.bool(forKey: Key.bottomTaps.rawValue)
        bottomApps = defaults.bool(forKey: Key.bottomApps.rawValue)
        magicMouse = defaults.bool(forKey: Key.magicMouse.rawValue)
        windowGestures = defaults.bool(forKey: Key.windowGestures.rawValue)
        appEdges = defaults.bool(forKey: Key.appEdges.rawValue)
        pauseInGames = defaults.bool(forKey: Key.pauseInGames.rawValue)
        excludedApps = Set(defaults.stringArray(forKey: Key.excludedApps.rawValue) ?? [])
        for corner in Corner.allCases {
            corners[corner] = defaults.string(forKey: Self.cornerKey(corner).rawValue).flatMap(CornerAction.init) ?? .off
            cornerTargets[corner] = defaults.string(forKey: Self.targetKey(corner).rawValue)
        }
    }
}

/// The current settings, shared with the touch threads. Written on the main
/// thread when a preference changes; read under a lock once per touch-down.
final class SettingsStore: Sendable {
    static let shared = SettingsStore()

    private let state: OSAllocatedUnfairLock<(settings: Settings, generation: Int)>

    private init() {
        UserDefaults.standard.register(defaults: Settings.registrationDefaults)
        state = OSAllocatedUnfairLock(initialState: (Settings(UserDefaults.standard), 0))
    }

    var snapshot: (settings: Settings, generation: Int) { state.withLock { $0 } }

    /// Re-reads `UserDefaults`; returns whether anything changed.
    @discardableResult
    func reload() -> Bool {
        let fresh = Settings(UserDefaults.standard)
        return state.withLock {
            guard $0.settings != fresh else { return false }
            $0 = (fresh, $0.generation + 1)
            return true
        }
    }
}
