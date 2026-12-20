import CoreGraphics
import Foundation
import os

/// Keeps the pointer where it was while a finger slides along an edge.
///
/// The pointer moves a little before a slide is claimed, so `mark` records it
/// when the finger lands and `hold` puts it back before freezing it. Every way
/// out of a slide calls `release`; a stuck pointer would make the Mac feel broken.
enum PointerHold {
    private static let state = OSAllocatedUnfairLock<(mark: CGPoint?, held: Bool)>(initialState: (nil, false))

    static func mark() {
        let location = CGEvent(source: nil)?.location
        state.withLock { $0.mark = location }
    }

    static func hold() {
        let mark = state.withLock { state -> CGPoint? in
            state.held = true
            return state.mark
        }
        if let mark { CGWarpMouseCursorPosition(mark) }
        CGAssociateMouseAndMouseCursorPosition(0)
        EventGuard.pointer.holdUntilReleased()
    }

    /// Called from the pointer guard for each move it swallows.
    static func snapBack() {
        let mark = state.withLock { $0.held ? $0.mark : nil }
        if let mark { CGWarpMouseCursorPosition(mark) }
    }

    static func release() {
        let wasHeld = state.withLock { state -> Bool in
            defer { state.held = false }
            return state.held
        }
        guard wasHeld else { return }
        EventGuard.pointer.release()
        CGAssociateMouseAndMouseCursorPosition(1)
    }

    /// A warp otherwise mutes the trackpad for a quarter of a second.
    static func prepare() {
        CGEventSource(stateID: .combinedSessionState)?.localEventsSuppressionInterval = 0
    }
}
