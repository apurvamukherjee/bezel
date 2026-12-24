import Dispatch
import Foundation

/// Sends values to something slow, such as a monitor over DDC or a Bluetooth speaker, one at a
/// time. While one is on its way only the newest waits, so a fast slide never builds a backlog
/// that keeps playing out after the finger has lifted.
public final class LatestWins<Value: Sendable>: @unchecked Sendable {
    private let queue: DispatchQueue
    private let send: @Sendable (Value) -> Void
    private let lock = NSLock()
    // Both under `lock`.
    private var waiting: Value?
    private var sending = false

    /// `send` runs on a queue of its own, never twice at once.
    public init(label: String, _ send: @escaping @Sendable (Value) -> Void) {
        queue = DispatchQueue(label: label, qos: .userInitiated)
        self.send = send
    }

    /// Returns at once.
    public func callAsFunction(_ value: Value) {
        lock.lock()
        waiting = value
        let start = !sending
        sending = true
        lock.unlock()
        if start { queue.async { [self] in drain() } }
    }

    private func drain() {
        while let next = take() { send(next) }
    }

    private func take() -> Value? {
        lock.lock()
        defer { lock.unlock() }
        let next = waiting
        waiting = nil
        if next == nil { sending = false }
        return next
    }
}
