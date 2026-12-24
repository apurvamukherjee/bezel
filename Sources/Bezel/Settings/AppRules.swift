import AppKit
import BezelCore

/// Changes the saved rules, one app at a time.
@MainActor
enum AppRules {
    static func edit(_ id: String, _ change: (inout AppRule) -> Void) {
        var rules = PlanStore.shared.settings.apps
        var rule = rules[id] ?? AppRule()
        change(&rule)
        rules[id] = rule
        save(rules)
    }

    /// Leaves the trackpad alone in one app, or stops doing so. A rule with nothing left to say goes.
    static func setRests(_ rests: Bool, in id: String) {
        edit(id) { $0.rests = rests }
        if PlanStore.shared.settings.apps[id] == AppRule() { remove(id) }
    }

    static func add(_ ids: [String]) {
        var rules = PlanStore.shared.settings.apps
        // A rule starts as "rest", the reason most apps are added; its edges are a click away.
        for id in ids where rules[id] == nil { rules[id] = AppRule(rests: true) }
        save(rules)
    }

    static func remove(_ id: String) {
        var rules = PlanStore.shared.settings.apps
        rules[id] = nil
        save(rules)
    }

    private static func save(_ rules: [String: AppRule]) {
        UserDefaults.standard.set(rules.mapValues(\.value), forKey: Settings.Key.appRules.rawValue)
        PlanStore.shared.reload()
    }

    /// An app as Finder shows it, or its identifier when it is no longer on this Mac.
    static func name(of id: String) -> String {
        url(of: id).map { FileManager.default.displayName(atPath: $0.path).replacingOccurrences(of: ".app", with: "") } ?? id
    }

    static func icon(of id: String) -> NSImage {
        url(of: id).map { NSWorkspace.shared.icon(forFile: $0.path) } ?? NSWorkspace.shared.icon(for: .applicationBundle)
    }

    static func url(of id: String) -> URL? { NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) }
}
