import Testing
@testable import BezelCore

private let safari = FrontApp(bundleID: "com.apple.Safari")

@Test func theTopEdgeFollowsTheApp() {
    #expect(Plan(settings: Settings(), app: safari).job(for: .top) == .tabs)
    #expect(Plan(settings: Settings(), app: FrontApp(bundleID: "com.apple.Terminal")).job(for: .top) == .keyboardLight)
    #expect(Plan(settings: Settings(), app: safari).job(for: .right) == .volume)
    var settings = Settings()
    settings.followsApps = false
    #expect(Plan(settings: settings, app: safari).job(for: .top) == .keyboardLight)
}

@Test func anEdgeSwitchedOffStaysOffInEveryApp() {
    var settings = Settings()
    settings.jobs[.top] = .nothing
    #expect(Plan(settings: settings, app: safari).job(for: .top) == .nothing)
    settings.apps["com.apple.Safari"] = AppRule(jobs: [.top: .zoom])
    #expect(Plan(settings: settings, app: safari).job(for: .top) == .zoom, "unless it was given a job there")
}

@Test func aRuleOfTheirOwnWins() {
    var settings = Settings()
    settings.apps["com.apple.Safari"] = AppRule(jobs: [.top: .volume, .bottom: .undo])
    let plan = Plan(settings: settings, app: safari)
    #expect(plan.job(for: .top) == .volume && plan.job(for: .bottom) == .undo && plan.job(for: .left) == .brightness)
    #expect(Plan(settings: settings).job(for: .bottom) == .tracks)
}

@Test func whenTheTrackpadIsLeftAlone() {
    var settings = Settings()
    #expect(!Plan(settings: settings).rests)
    #expect(Plan(settings: settings, paused: true).rests)
    #expect(Plan(settings: settings, app: FrontApp(bundleID: "game", isGame: true)).rests)
    settings.apps["com.apple.Safari"] = AppRule(rests: true)
    #expect(Plan(settings: settings, app: safari).rests)
    settings.enabled = false
    #expect(Plan(settings: settings).rests)
}

@Test func theLayoutHasOnlyWhatWorks() {
    var settings = Settings()
    settings.jobs[.left] = .nothing
    settings.bottomTaps = true
    settings.holds[.bottomRight] = CornerJob(.lockScreen)
    let layout = Plan(settings: settings).layout(surface: surface)
    #expect(layout.slideEdges == [.right, .top, .bottom] && layout.tapEdges == .bottom)
    #expect(layout.corners == [CornerSet(.topLeft), CornerSet(.topRight)] && layout.holdCorners == CornerSet(.bottomRight))
    let mouse = Plan(settings: settings).layout(surface: Vec2(55, 105), mouse: true)
    #expect(mouse.slideEdges == .right && mouse.corners.isEmpty && mouse.holdCorners.isEmpty)
}
