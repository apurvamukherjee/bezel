import AppKit
import BezelCore
import os

/// SwiftUI has a `Settings` of its own; inside Bezel the name means the preferences.
typealias Settings = BezelCore.Settings

/// The one place that knows what the trackpad does now. The main thread works out a `Plan`
/// when a preference, the app in front or a pause changes; a touch thread reads the latest
/// under a lock once per touch-down, never per frame.
final class PlanStore: Sendable {
    static let shared = PlanStore()

    struct Snapshot: Sendable {
        var plan: Plan
        /// The settings window is open and draws the fingers as they move.
        var watched = false
        var generation = 0
    }

    private struct State {
        var settings: Settings
        var app = FrontApp()
        var paused = false
        var snapshot: Snapshot
    }

    private let state: OSAllocatedUnfairLock<State>

    private init() {
        let defaults = UserDefaults.standard
        Self.migrate(defaults)
        defaults.register(defaults: Settings().values)
        let settings = Settings { defaults.object(forKey: $0.rawValue) }
        state = OSAllocatedUnfairLock(initialState: State(settings: settings, snapshot: Snapshot(plan: Plan(settings: settings))))
    }

    var snapshot: Snapshot { state.withLock { $0.snapshot } }
    var settings: Settings { state.withLock { $0.settings } }
    /// The app in front, or the last one that was before Bezel's own window.
    var app: FrontApp { state.withLock { $0.app } }

    /// Re-reads the preferences after any of them changed.
    func reload() {
        let fresh = Settings { UserDefaults.standard.object(forKey: $0.rawValue) }
        update { $0.settings = fresh }
    }

    func set(app: FrontApp) { update { $0.app = app } }
    func set(paused: Bool) { update { $0.paused = paused } }

    func set(watched: Bool) {
        state.withLock {
            $0.snapshot.watched = watched
            $0.snapshot.generation += 1
        }
    }

    /// Writes settings over the current ones, as an import or a reset does.
    @MainActor func replace(with settings: Settings) {
        for (key, value) in settings.values { UserDefaults.standard.set(value, forKey: key) }
        reload()
    }

    private func update(_ change: @Sendable (inout State) -> Void) {
        state.withLock {
            change(&$0)
            let plan = Plan(settings: $0.settings, app: $0.app, paused: $0.paused)
            guard plan != $0.snapshot.plan else { return }
            $0.snapshot.plan = plan
            $0.snapshot.generation += 1
        }
    }

    private static func migrate(_ defaults: UserDefaults) {
        let key = SettingsMigration.versionKey
        guard defaults.integer(forKey: key) < SettingsMigration.current else { return }
        // Only what was saved: a default read back here would look like a choice.
        let saved = Bundle.main.bundleIdentifier.flatMap(defaults.persistentDomain(forName:)) ?? [:]
        for (key, value) in SettingsMigration.fromFixedEdges(saved) { defaults.set(value, forKey: key) }
        defaults.set(SettingsMigration.current, forKey: key)
    }
}

/// Tells the plan which app is in front, by one notification per switch.
@MainActor
enum AppWatcher {
    private static var observer: NSObjectProtocol?

    static func start() {
        guard observer == nil else { return }
        update(NSWorkspace.shared.frontmostApplication)
        observer = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            MainActor.assumeIsolated { update(app) }
        }
    }

    private static func update(_ app: NSRunningApplication?) {
        let category = app?.bundleURL.flatMap { Bundle(url: $0)?.object(forInfoDictionaryKey: "LSApplicationCategoryType") as? String }
        PlanStore.shared.set(app: FrontApp(bundleID: app?.bundleIdentifier, isGame: AppContext.isGame(category: category)))
    }
}
