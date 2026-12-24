/// The app in front, as far as the edges care.
public struct FrontApp: Sendable, Equatable {
    public var bundleID: String?
    public var isGame: Bool

    public init(bundleID: String? = nil, isGame: Bool = false) {
        self.bundleID = bundleID
        self.isGame = isGame
    }
}

/// What the trackpad does right now: the settings, seen through the app in front.
/// Worked out when either changes, so a touch only has to read it.
public struct Plan: Sendable, Equatable {
    public let settings: Settings
    /// Every edge or corner is being left alone: switched off, paused, or because of the app in front.
    public let rests: Bool
    private let jobs: [Edge: EdgeJob]

    public init(settings: Settings, app: FrontApp = FrontApp(), paused: Bool = false) {
        self.settings = settings
        let rule = app.bundleID.flatMap { settings.apps[$0] }
        rests = !settings.enabled || paused || rule?.rests == true || settings.pauseInGames && app.isGame
        var jobs = settings.jobs
        // An edge switched off everywhere stays off, unless the person gave it a job in this very app.
        if settings.followsApps, jobs[.top] != .nothing, let preset = AppContext.topEdge(for: app.bundleID) { jobs[.top] = preset }
        if let rule { jobs.merge(rule.jobs) { _, own in own } }
        self.jobs = jobs
    }

    public func job(for edge: Edge) -> EdgeJob { jobs[edge] ?? .nothing }

    /// A mouse has only its two sides: its top and bottom are where the hand holds it.
    public func layout(surface: Vec2, mouse: Bool = false) -> Layout {
        let working = EdgeSet(Edge.allCases.filter { job(for: $0) != .nothing }.map(EdgeSet.init))
        if mouse {
            return Layout(surface: surface, band: settings.bandWidth, slideEdges: working.intersection([.left, .right]), corners: [])
        }
        return Layout(
            surface: surface,
            band: settings.bandWidth,
            slideEdges: working,
            tapEdges: settings.bottomTaps && working.contains(.bottom) ? [.bottom] : [],
            corners: Self.busy(settings.doubleTaps),
            holdCorners: Self.busy(settings.holds),
            activeArea: settings.activeArea,
            activeFromTop: settings.activeFromTop
        )
    }

    private static func busy(_ corners: [Corner: CornerJob]) -> CornerSet {
        CornerSet(corners.filter { $0.value.action != .off }.map { CornerSet($0.key) })
    }
}
