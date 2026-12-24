import AppKit
import BezelCore
import IOKit

private let frameCallback: MTFrameCallback = { _, touches, count, time, _, refcon in
    guard let refcon else { return }
    Unmanaged<DeviceSession>.fromOpaque(refcon).takeUnretainedValue().handle(touches: touches, count: count, time: time)
}

/// Finds the trackpads, starts them, and starts them again whenever macOS
/// wakes, switches user or a trackpad comes and goes. Nothing here runs
/// between those events: no timers, no polling.
@MainActor
final class TouchEngine {
    static let shared = TouchEngine()

    private var devices: CFArray?
    private var sessions: [DeviceSession] = []
    /// The last set of sessions, kept alive a while after stopping: a frame
    /// already in flight on a touch thread may still reach one.
    private var retired: [DeviceSession] = []
    private var pendingRestart: DispatchWorkItem?
    private var notificationPort: IONotificationPortRef?
    private var observers: [NSObjectProtocol] = []

    /// Magic Mouse families. A surface taller than it is wide is a mouse too,
    /// which covers models whose family id isn't listed here.
    private static let mouseFamilies: Set<Int32> = [112, 113]

    var isAvailable: Bool { Multitouch.shared != nil }
    #if REPLAY
    /// The played trackpad counts too.
    var deviceCount: Int { sessions.count + 1 }
    #else
    var deviceCount: Int { sessions.count }
    #endif

    func start() {
        guard sessions.isEmpty, let mt = Multitouch.shared else { return }
        PointerHold.prepare()
        let list = mt.createList().takeRetainedValue()
        devices = list
        for index in 0 ..< CFArrayGetCount(list) {
            guard let raw = CFArrayGetValueAtIndex(list, index) else { continue }
            let device = MTDevice(mutating: raw)
            var family: Int32 = 0
            _ = mt.familyID(device, &family)
            var width: Int32 = 0, height: Int32 = 0
            _ = mt.surface(device, &width, &height)
            guard width > 0, height > 0 else { continue }
            let isMouse = Self.mouseFamilies.contains(family) || height > width
            var id: UInt64 = 0
            _ = mt.deviceID(device, &id)
            // The surface comes in hundredths of a millimetre.
            let surface = Vec2(Double(width) / 100, Double(height) / 100)
            let session = DeviceSession(device: device, surface: surface, deviceID: id, isMouse: isMouse)
            mt.register(device, frameCallback, Unmanaged.passUnretained(session).toOpaque())
            guard mt.start(device, 0) == 0 else {
                mt.unregister(device, frameCallback)
                continue
            }
            sessions.append(session)
        }
        Log.touch.info("started \(self.sessions.count) multitouch devices")
        watchSystem()
    }

    func stop() {
        guard let mt = Multitouch.shared else { return }
        for session in sessions {
            mt.unregister(session.device, frameCallback)
            _ = mt.stop(session.device)
        }
        // A slide cut off in the middle never ends by itself; give back all it was holding.
        PointerHold.release()
        AppSwitcher.release()
        EventGuard.scrolls.release()
        HUD.letGo()
        retired = sessions
        sessions = []
    }

    /// Stops now and starts again after `delay`, folding a burst of events into one restart.
    func restart(after delay: TimeInterval) {
        stop()
        pendingRestart?.cancel()
        let work = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated {
                self?.devices = nil
                self?.start()
            }
        }
        pendingRestart = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    private func watchSystem() {
        guard observers.isEmpty else { return }
        let center = NSWorkspace.shared.notificationCenter
        let on: (Notification.Name, @escaping @MainActor () -> Void) -> NSObjectProtocol = { name, action in
            center.addObserver(forName: name, object: nil, queue: .main) { _ in MainActor.assumeIsolated(action) }
        }
        observers = [
            on(NSWorkspace.willSleepNotification) { [weak self] in self?.pendingRestart?.cancel(); self?.stop() },
            on(NSWorkspace.didWakeNotification) { [weak self] in self?.restart(after: 2) },
            on(NSWorkspace.sessionDidResignActiveNotification) { [weak self] in self?.pendingRestart?.cancel(); self?.stop() },
            on(NSWorkspace.sessionDidBecomeActiveNotification) { [weak self] in self?.restart(after: 1) },
        ]
        watchDevices()
    }

    /// IOKit tells us when a multitouch device appears or goes away.
    private func watchDevices() {
        guard let port = IONotificationPortCreate(kIOMainPortDefault) else { return }
        notificationPort = port
        CFRunLoopAddSource(CFRunLoopGetMain(), IONotificationPortGetRunLoopSource(port).takeUnretainedValue(), .defaultMode)
        let context = Unmanaged.passUnretained(self).toOpaque()
        let changed: IOServiceMatchingCallback = { context, iterator in
            drainIterator(iterator)
            guard let context else { return }
            let engine = Unmanaged<TouchEngine>.fromOpaque(context).takeUnretainedValue()
            MainActor.assumeIsolated { engine.restart(after: 1.5) }
        }
        for type in [kIOFirstMatchNotification, kIOTerminatedNotification] {
            var iterator: io_iterator_t = 0
            let matching = IOServiceMatching("AppleMultitouchDevice")
            if IOServiceAddMatchingNotification(port, type, matching, changed, context, &iterator) == KERN_SUCCESS {
                // Draining arms the notification; the devices already here are not news.
                drainIterator(iterator)
            }
        }
    }

}

private func drainIterator(_ iterator: io_iterator_t) {
    while case let service = IOIteratorNext(iterator), service != 0 { IOObjectRelease(service) }
}
