/// What a corner does when it is double-tapped or held.
public enum CornerAction: String, CaseIterable, Sendable {
    case off
    case mute, muteMic, switchOutput, playPause, nextTrack, previousTrack
    case missionControl, appWindows, showDesktop, spotlight, emoji
    case fillWindow, leftHalf, rightHalf
    case screenshot, copyArea, keepAwake, darkMode, lockScreen, sleepDisplay
    case keys, shortcut, openApp, openLink

    /// Whether the action has to be told what to press, run or open.
    public var needsTarget: Bool {
        switch self {
        case .keys, .shortcut, .openApp, .openLink: true
        default: false
        }
    }
}

/// An action and what it presses, runs or opens.
public struct CornerJob: Sendable, Equatable {
    public var action: CornerAction
    /// The keys, the shortcut's name, the app's path or the link.
    public var target: String

    public init(_ action: CornerAction, target: String = "") {
        self.action = action
        self.target = target
    }

    /// Missing what it needs, so doing it would do nothing.
    public var isUnfinished: Bool { action.needsTarget && target.isEmpty }
}
