import BezelCore
import CoreGraphics
import Observation

/// What the fingers are doing, for the drawing in the settings window. Fed only while that window is open.
@MainActor
@Observable
final class LiveTrackpad {
    static let shared = LiveTrackpad()

    /// 0…1 across the surface, from its bottom left.
    var fingers: [CGPoint] = []
    private(set) var sliding: Edge?
    /// The corner that just did something, and a count so the same corner twice reads as two.
    private(set) var fired: (corner: Corner, count: Int)?

    private var viewers = 0

    private init() {}

    func open() {
        viewers += 1
        PlanStore.shared.set(watched: true)
    }

    func close() {
        viewers = max(viewers - 1, 0)
        guard viewers == 0 else { return }
        PlanStore.shared.set(watched: false)
        fingers = []
        sliding = nil
        fired = nil
    }

    func saw(_ event: GestureEvent) {
        switch event {
        case .slideBegan(let edge): sliding = edge
        case .slideEnded: sliding = nil
        case .doubleTap(let corner), .held(let corner): fired = (corner, (fired?.count ?? 0) + 1)
        default: break
        }
    }
}
