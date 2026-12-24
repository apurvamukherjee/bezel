import Foundation
import Testing
@testable import BezelCore

@Test func keyCombosSurviveBeingSaved() {
    let everything: KeyCombo.Modifiers = [.function, .control, .option, .shift, .command]
    for combo in [KeyCombo(6, .command), KeyCombo(124), KeyCombo(48, [.control, .shift]), KeyCombo(3, everything)] {
        #expect(KeyCombo(rawValue: combo.rawValue) == combo)
    }
    #expect(KeyCombo(6, [.shift, .command]).rawValue == "shift+cmd+6")
    #expect(KeyCombo(6, [.shift, .command]).modifiers.symbols == "⇧⌘")
    #expect(KeyCombo(rawValue: "cmd+") == nil)
    #expect(KeyCombo(rawValue: "hyper+6") == nil)
    #expect(KeyCombo(rawValue: "cmd+900") == nil)
}

@Test func aLetterAloneIsNotAShortcut() {
    #expect(!KeyCombo(6).isUsable)
    #expect(!KeyCombo(6, .shift).isUsable)
    #expect(KeyCombo(6, .command).isUsable)
    #expect(KeyCombo(122).isUsable, "F1 types nothing, so it can stand alone")
}

@Test func jobsSurviveBeingSaved() {
    let own = EdgeJob.keys(back: KeyCombo(33, .command), forward: KeyCombo(30, .command))
    let all = EdgeJob.ready + [.nothing, .keys(back: nil, forward: nil), own]
    for job in all { #expect(EdgeJob(rawValue: job.rawValue) == job) }
    #expect(EdgeJob(rawValue: "teleport") == nil)
}

@Test func settingsSurviveBeingSaved() {
    let settings = personal()
    let saved = settings.values
    #expect(Settings { saved[$0.rawValue] } == settings)
    #expect(Settings { _ in nil } == Settings())
}

@Test func everyKeyIsWritten() {
    #expect(Set(Settings().values.keys) == Set(Settings.Key.allCases.map(\.rawValue)))
}

@Test func damagedPreferencesReadAsDefaults() {
    let broken: [String: Any] = [
        "enabled": "maybe", "jobRight": "teleport", "bandWidth": 400.0, "sensitivity": -3.0, "haptics": 12,
        "appRules": ["com.example.app": "nonsense", "com.example.other": ["top": "teleport", "left": "undo"]],
        "cornerTopLeft": 7,
    ]
    let settings = Settings { broken[$0.rawValue] }
    #expect(settings.enabled)
    #expect(settings.jobs[.right] == .volume)
    #expect(settings.bandWidth == 12 && settings.sensitivity == 0.5)
    #expect(settings.haptics == .medium)
    #expect(settings.apps == ["com.example.other": AppRule(jobs: [.left: .undo])])
    #expect(settings.doubleTaps[.topLeft] == CornerJob(.missionControl))
}

@Test func aSettingsFileComesBackTheSame() throws {
    let settings = personal()
    #expect(try SettingsFile.settings(from: SettingsFile.data(for: settings)) == settings)
}

@Test func otherFilesAreNotSettings() {
    #expect(throws: SettingsFile.Failure.notSettings) { try SettingsFile.settings(from: Data("{\"name\": \"theme\"}".utf8)) }
    #expect(throws: SettingsFile.Failure.notSettings) { try SettingsFile.settings(from: Data("hello".utf8)) }
    #expect(throws: SettingsFile.Failure.tooNew) { try SettingsFile.settings(from: Data("{\"bezel\": 99}".utf8)) }
}

@Test func untouchedPreferencesNeedNoMigration() {
    #expect(SettingsMigration.fromFixedEdges([:]).isEmpty)
    #expect(SettingsMigration.fromFixedEdges(["edgeRight": true, "bandWidth": 8.0]).isEmpty)
}

@Test func fixedEdgesBecomeJobs() {
    let old: [String: Any] = [
        "swapSides": true, "edgeTop": false, "bottomApps": true, "reverseSwipe": true, "bandWidth": 8.0,
        "excludedApps": ["com.example.game", "com.example.game"],
    ]
    let new = old.merging(SettingsMigration.fromFixedEdges(old)) { _, fresh in fresh }
    let settings = Settings { new[$0.rawValue] }
    #expect(settings.jobs == [.right: .brightness, .left: .volume, .top: .nothing, .bottom: .apps])
    #expect(settings.reversed == .bottom)
    #expect(settings.bandWidth == 8)
    #expect(settings.apps == ["com.example.game": AppRule(rests: true)])
}

/// Settings that differ from the defaults everywhere they can.
private func personal() -> Settings {
    var settings = Settings()
    settings.enabled = false
    settings.jobs = [.left: .undo, .right: .microphone, .top: .nothing, .bottom: .keys(back: KeyCombo(33, .command), forward: nil)]
    settings.reversed = [.left, .bottom]
    settings.bandWidth = 7.5
    settings.sensitivity = 1.4
    settings.activeArea = .half
    settings.activeFromTop = true
    settings.requiredModifier = .fn
    settings.palmRejection = false
    settings.haptics = .strong
    settings.levelDisplay = .edge
    settings.preciseSliding = true
    settings.pointerHold = false
    settings.bottomTaps = true
    settings.doubleTaps[.bottomLeft] = CornerJob(.openLink, target: "example.com")
    settings.holds[.topRight] = CornerJob(.keys, target: "cmd+6")
    settings.magicMouse = true
    settings.windowGestures = true
    settings.followsApps = false
    settings.pauseInGames = false
    settings.apps = ["com.apple.Safari": AppRule(jobs: [.left: .tabs, .top: .nothing]), "com.apple.Music": AppRule(rests: true)]
    return settings
}
