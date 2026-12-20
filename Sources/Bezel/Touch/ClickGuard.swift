import CoreGraphics
import Foundation
import os

/// With tap-to-click on, tapping a corner also clicks wherever the pointer is,
/// so a double-tap for Mission Control would double-click a file. While a
/// finger is down in a corner, and for a moment after, this holds back clicks.
///
/// The event tap exists only while Bezel can use it and is switched on only
/// for those moments, so ordinary clicks never pass through Bezel.
final class ClickGuard: @unchecked Sendable {
    static let shared = ClickGuard()

    // The tap and the generation are only touched on `queue`.
    private let queue = DispatchQueue(label: "bezel.clickguard", qos: .userInteractive)
    private var tap: CFMachPort?
    private var generation = 0

    /// How long clicks stay held back after the last corner touch.
    private static let window: TimeInterval = 0.65

    private init() {}

    static var tapToClick: Bool {
        UserDefaults(suiteName: "com.apple.AppleMultitouchTrackpad")?.bool(forKey: "Clicking") == true
            || UserDefaults(suiteName: "com.apple.driver.AppleBluetoothMultitouch.trackpad")?.bool(forKey: "Clicking") == true
    }

    /// Holds clicks back from now until `window` after the last call.
    func hold() {
        queue.async { [self] in
            guard let tap = tap ?? makeTap() else { return }
            CGEvent.tapEnable(tap: tap, enable: true)
            generation += 1
            let mine = generation
            queue.asyncAfter(deadline: .now() + Self.window) { [self] in
                if generation == mine { CGEvent.tapEnable(tap: tap, enable: false) }
            }
        }
    }

    func release() {
        queue.async { [self] in
            generation += 1
            if let tap { CGEvent.tapEnable(tap: tap, enable: false) }
        }
    }

    private func makeTap() -> CFMachPort? {
        let types: [CGEventType] = [.leftMouseDown, .leftMouseUp, .rightMouseDown, .rightMouseUp]
        let mask = types.reduce(CGEventMask(0)) { $0 | (1 << $1.rawValue) }
        guard let port = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: { _, type, event, _ in
                // macOS turns a slow tap off; it is switched back on by the next hold.
                if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput { return Unmanaged.passUnretained(event) }
                return nil
            },
            userInfo: nil
        ) else { return nil }
        CGEvent.tapEnable(tap: port, enable: false)
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, port, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        tap = port
        return port
    }
}
