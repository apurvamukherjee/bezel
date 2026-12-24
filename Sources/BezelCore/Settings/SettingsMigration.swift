import Foundation

/// Carries preferences forward from versions that stored them differently.
public enum SettingsMigration {
    /// The key holding which layout the preferences are in, and the layout this version writes.
    public static let versionKey = "settingsVersion"
    public static let current = 2

    /// What to write so that preferences saved by 0.3 and earlier mean the same now. `old` holds only
    /// what was really saved, not defaults. The old keys stay, so going back a version loses nothing.
    ///
    /// Before 0.4 each edge had one job and a switch, the sides could swap, the bottom edge chose
    /// between tracks and apps, and apps could only be left alone.
    public static func fromFixedEdges(_ old: [String: Any]) -> [String: Any] {
        func flag(_ key: String, _ fallback: Bool) -> Bool { old[key] as? Bool ?? fallback }
        var new: [String: Any] = [:]
        func set(_ edge: Edge, _ switchKey: String, _ job: EdgeJob) {
            let job = flag(switchKey, true) ? job : .nothing
            if job != Settings().jobs[edge] { new[Settings.jobKey(edge).rawValue] = job.rawValue }
        }
        let swapped = flag("swapSides", false)
        set(.right, "edgeRight", swapped ? .brightness : .volume)
        set(.left, "edgeLeft", swapped ? .volume : .brightness)
        set(.top, "edgeTop", .keyboardLight)
        set(.bottom, "edgeBottom", flag("bottomApps", false) ? .apps : .tracks)
        if flag("reverseSwipe", false) { new[Settings.Key.reversedEdges.rawValue] = Int(EdgeSet.bottom.rawValue) }
        if let excluded = old["excludedApps"] as? [String], !excluded.isEmpty {
            let rules = excluded.map { ($0, AppRule(rests: true).value) }
            new[Settings.Key.appRules.rawValue] = Dictionary(rules, uniquingKeysWith: { first, _ in first })
        }
        return new
    }
}
