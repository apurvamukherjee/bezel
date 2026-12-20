import ApplicationServices
import CoreGraphics
import Foundation

/// Holds back one kind of input for a moment, when a touch Bezel is handling
/// would otherwise also reach the app under the pointer:
///
/// - `clicks`: with tap-to-click on, tapping a corner also clicks wherever the
///   pointer is, so a double-tap for Mission Control would double-click a file.
/// - `scrolls`: a finger sliding on a Magic Mouse, or two on a title bar,
///   also scrolls the window under the pointer.
/// - `pointer`: macOS 26 can ignore the request to freeze the pointer, so
///   each move during a slide is swallowed and the pointer put back.
///
/// Each event tap is created once and stays switched off except for those
/// moments, so ordinary input never passes through Bezel.
final class EventGuard: @unchecked Sendable {
    static let clicks = EventGuard(types: [.leftMouseDown, .leftMouseUp, .rightMouseDown, .rightMouseUp], linger: 0.65)
    /// Lingers long enough to swallow the momentum that follows a scroll.
    static let scrolls = EventGuard(types: [.scrollWheel], linger: 0.8)
    static let pointer = EventGuard(types: [.mouseMoved], linger: 0)

    private let types: [CGEventType]
    private let linger: TimeInterval
    // The tap and the generation are only touched on `queue`.
    private let queue: DispatchQueue
    private var tap: CFMachPort?
    private var generation = 0

    private init(types: [CGEventType], linger: TimeInterval) {
        self.types = types
        self.linger = linger
        queue = DispatchQueue(label: "bezel.guard.\(types[0].rawValue)", qos: .userInteractive)
    }

    static var tapToClick: Bool {
        trackpad?.bool(forKey: "Clicking") == true || bluetoothTrackpad?.bool(forKey: "Clicking") == true
    }

    // UserDefaults is thread-safe; Swift can't see that.
    nonisolated(unsafe) private static let trackpad = UserDefaults(suiteName: "com.apple.AppleMultitouchTrackpad")
    nonisolated(unsafe) private static let bluetoothTrackpad = UserDefaults(suiteName: "com.apple.driver.AppleBluetoothMultitouch.trackpad")

    /// Holds input back from now until `linger` after the last call.
    func hold() {
        queue.async { [self] in
            guard let tap = tap ?? makeTap() else { return }
            CGEvent.tapEnable(tap: tap, enable: true)
            generation += 1
            let mine = generation
            queue.asyncAfter(deadline: .now() + linger) { [self] in
                if generation == mine, let tap = self.tap { CGEvent.tapEnable(tap: tap, enable: false) }
            }
        }
    }

    /// Holds input back until `release`, however long that takes.
    func holdUntilReleased() {
        queue.async { [self] in
            guard let tap = tap ?? makeTap() else { return }
            generation += 1
            CGEvent.tapEnable(tap: tap, enable: true)
        }
    }

    /// Lets input through again after `linger`, or at once.
    func release(now: Bool = true) {
        if now {
            queue.async { [self] in
                generation += 1
                if let tap { CGEvent.tapEnable(tap: tap, enable: false) }
            }
        } else {
            hold()
        }
    }

    /// Removes the tap. Called when Accessibility is taken away: a tap left in
    /// place then can stall input for the whole system.
    func invalidate() {
        queue.async { [self] in
            generation += 1
            if let tap {
                CGEvent.tapEnable(tap: tap, enable: false)
                CFMachPortInvalidate(tap)
            }
            tap = nil
        }
    }

    private func makeTap() -> CFMachPort? {
        guard AXIsProcessTrusted() else { return nil }
        let mask = types.reduce(CGEventMask(0)) { $0 | (1 << $1.rawValue) }
        guard let port = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: { _, type, event, _ in
                // macOS turns a slow tap off; the next hold switches it back on.
                if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput { return Unmanaged.passUnretained(event) }
                if type == .mouseMoved { PointerHold.snapBack() }
                return nil
            },
            userInfo: nil
        ) else { return nil }
        CGEvent.tapEnable(tap: port, enable: false)
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, port, 0)
        CFRunLoopAddSource(TapThread.runLoop, source, .defaultMode)
        CFRunLoopWakeUp(TapThread.runLoop)
        tap = port
        return port
    }
}

/// The run loop every event tap is served on. On the main thread a stall in
/// Settings or menu tracking, landing while a tap is live, would hold up the
/// input it guards and get the tap switched off.
enum TapThread {
    nonisolated(unsafe) static let runLoop: CFRunLoop = {
        final class Box: @unchecked Sendable { var loop: CFRunLoop? }
        let box = Box()
        let ready = DispatchSemaphore(value: 0)
        let thread = Thread {
            let loop = CFRunLoopGetCurrent()
            box.loop = loop
            // A source that never fires parks the run loop; with no sources it would return at once.
            var context = CFRunLoopSourceContext()
            CFRunLoopAddSource(loop, CFRunLoopSourceCreate(kCFAllocatorDefault, 0, &context), .defaultMode)
            ready.signal()
            CFRunLoopRun()
        }
        thread.name = "bezel.taps"
        thread.qualityOfService = .userInteractive
        thread.start()
        ready.wait()
        guard let loop = box.loop else { fatalError("the tap thread has no run loop") }
        return loop
    }()
}
