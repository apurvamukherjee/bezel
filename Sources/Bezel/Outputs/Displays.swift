import AppKit
import BezelCore
import CoreGraphics

/// Which screen a brightness slide is for.
enum BrightnessTarget {
    /// The Mac's own; nil until it has been built, or on a Mac that won't say its level.
    case builtIn(Display?)
    /// A display Bezel drives itself. `dims` says whether the slide may go past zero, which takes the gamma table.
    case external(Display, dims: Bool)
    /// One that is somebody else's to change, or not known yet: the keyboard's keys go wherever macOS sends them.
    case keys
}

/// A display whose brightness Bezel sets itself: through DisplayServices
/// (Apple displays), DDC (most other monitors) or, failing both, by dimming
/// its gamma. Past 0 % it keeps dimming with gamma, down to `floor`.
final class Display: @unchecked Sendable {
    enum Route {
        case displayServices
        case ddc(DDCPort, max: UInt16)
        case gamma
    }

    let id: CGDirectDisplayID
    let route: Route
    static let floor = -0.5

    private let lock = NSLock()
    /// From `floor` (dimmed past zero) to 1, as last read or set. Under `lock`.
    private var level: Double
    private var send: LatestWins<Double>?
    // Only touched by the write in progress.
    private var original: (red: [CGGammaValue], green: [CGGammaValue], blue: [CGGammaValue])?

    init(id: CGDirectDisplayID, route: Route, level: Double) {
        self.id = id
        self.route = route
        self.level = level
        // Weak, because a display can be unplugged with a level still on its way to it.
        send = LatestWins(label: "bezel.display.\(id)") { [weak self] in self?.apply($0) }
    }

    /// The level now. Displays that answer at once are asked, as the keys, Control Centre or
    /// the ambient light sensor may have changed them; the rest are taken to be where Bezel left them.
    var current: Double? {
        lock.lock()
        defer { lock.unlock() }
        if case .displayServices = route, level >= 0, let read = Displays.brightness(of: id) { level = read }
        return level
    }

    /// The lowest level: gamma alone has nothing below zero left to give.
    var lowest: Double { if case .gamma = route { 0 } else { Self.floor } }

    /// Sets the level without waiting for the display.
    func set(_ value: Double) {
        lock.lock()
        level = value
        lock.unlock()
        send?(value)
    }

    private func apply(_ value: Double) {
        let positive = max(value, 0)
        switch route {
        case .displayServices:
            _ = Displays.setDisplayServices?(id, Float(positive))
            dim(value < 0 ? value : 0)
        case .ddc(let port, let max):
            _ = port.write(DDCPort.brightness, UInt16((positive * Double(max)).rounded()))
            dim(value < 0 ? value : 0)
        case .gamma:
            // Gamma alone: 0 % is the floor, a dark but visible screen.
            dim(value - 1)
        }
    }

    /// Scales the gamma table: 0 leaves it alone, `floor` and below dim to a fifth.
    private func dim(_ amount: Double) {
        let factor = 1 + max(amount, Self.floor) * 1.6
        if factor >= 0.999 {
            if original != nil { CGDisplayRestoreColorSyncSettings() }
            original = nil
            return
        }
        if original == nil { original = Self.gamma(of: id) }
        guard let original else { return }
        let scale = CGGammaValue(factor)
        _ = CGSetDisplayTransferByTable(
            id, UInt32(original.red.count),
            original.red.map { $0 * scale }, original.green.map { $0 * scale }, original.blue.map { $0 * scale }
        )
    }

    private static func gamma(of id: CGDirectDisplayID) -> ([CGGammaValue], [CGGammaValue], [CGGammaValue])? {
        let capacity = CGDisplayGammaTableCapacity(id)
        var red = [CGGammaValue](repeating: 0, count: Int(capacity))
        var green = red, blue = red
        var count: UInt32 = 0
        guard CGGetDisplayTransferByTable(id, capacity, &red, &green, &blue, &count) == .success, count > 0 else { return nil }
        return (Array(red.prefix(Int(count))), Array(green.prefix(Int(count))), Array(blue.prefix(Int(count))))
    }
}

enum Displays {
    private static let cache = DisplayCache()
    /// Building a display can mean DDC reads that take a moment, so it never happens on a touch thread.
    private static let warmQueue = DispatchQueue(label: "bezel.displays", qos: .utility)

    /// The brightness target for the screen under `point`, in global display coordinates.
    /// Only reads the cache: a display not built yet gets the keys this once.
    static func target(at point: CGPoint) -> BrightnessTarget {
        var id: CGDirectDisplayID = 0
        var count: UInt32 = 0
        guard CGGetDisplaysWithPoint(point, 1, &id, &count) == .success, count == 1 else { return .keys }
        if CGDisplayIsBuiltin(id) != 0 { return .builtIn(cache.display(for: id)) }
        let others = otherApps
        guard !others.ownBrightness else { return .keys }
        guard let display = cache.display(for: id) else {
            warm()
            return .keys
        }
        if case .gamma = display.route, others.ownGamma { return .keys }
        return .external(display, dims: !others.ownGamma)
    }

    /// Builds every display in the background: at launch and after the arrangement changes.
    static func warm() {
        warmQueue.async {
            var ids = [CGDirectDisplayID](repeating: 0, count: 16)
            var count: UInt32 = 0
            CGGetOnlineDisplayList(16, &ids, &count)
            for id in ids.prefix(Int(count)) where cache.display(for: id) == nil {
                if let display = make(id) { cache.store(display) }
            }
        }
    }

    /// Forgets every display, after the arrangement changes, and builds them again.
    static func invalidate() {
        cache.clear()
        warm()
    }

    /// Apps already running that Bezel steps aside for: brightness apps that
    /// intercept the keys and drive monitors, and f.lux, whose gamma table and
    /// Bezel's would cancel each other out.
    private static var otherApps: (ownBrightness: Bool, ownGamma: Bool) {
        let ids = Set(NSWorkspace.shared.runningApplications.compactMap(\.bundleIdentifier))
        return (ids.contains("me.guillaumeb.MonitorControl") || ids.contains("pro.betterdisplay.BetterDisplay"),
                ids.contains("org.herf.Flux"))
    }

    private static func make(_ id: CGDirectDisplayID) -> Display? {
        if canChange?(id) == true, let level = brightness(of: id) {
            return Display(id: id, route: .displayServices, level: level)
        }
        // The Mac's own screen has no monitor behind it to talk to; the keys still work.
        guard CGDisplayIsBuiltin(id) == 0 else { return nil }
        let ports = DDCPort.externalPorts()
        let vendor = CGDisplayVendorNumber(id), model = CGDisplayModelNumber(id), serial = CGDisplaySerialNumber(id)
        let match = ports.first { $0.vendor == vendor && $0.model == model && (serial == 0 || $0.serial == serial) }
            ?? (ports.count == 1 && externalCount == 1 ? ports.first : nil)
        if let port = match?.port, let reading = port.read(DDCPort.brightness) {
            return Display(id: id, route: .ddc(port, max: reading.max), level: Double(reading.current) / Double(reading.max))
        }
        return Display(id: id, route: .gamma, level: 1)
    }

    private static var externalCount: Int {
        var ids = [CGDirectDisplayID](repeating: 0, count: 16)
        var count: UInt32 = 0
        CGGetOnlineDisplayList(16, &ids, &count)
        return ids.prefix(Int(count)).filter { CGDisplayIsBuiltin($0) == 0 }.count
    }

    // A dlopen handle is immutable once returned; Swift just can't tell.
    nonisolated(unsafe) private static let services = dlopen(
        "/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_LAZY
    )

    static let setDisplayServices: (@convention(c) (CGDirectDisplayID, Float) -> Int32)? = {
        dlsym(services, "DisplayServicesSetBrightness").map {
            unsafeBitCast($0, to: (@convention(c) (CGDirectDisplayID, Float) -> Int32).self)
        }
    }()

    static func brightness(of id: CGDirectDisplayID) -> Double? {
        var value = Float(0)
        guard let get = getDisplayServices, get(id, &value) == 0 else { return nil }
        return Double(value)
    }

    private static let getDisplayServices: (@convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32)? = {
        dlsym(services, "DisplayServicesGetBrightness").map {
            unsafeBitCast($0, to: (@convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32).self)
        }
    }()

    private static let canChange: (@convention(c) (CGDirectDisplayID) -> Bool)? = {
        dlsym(services, "DisplayServicesCanChangeBrightness").map {
            unsafeBitCast($0, to: (@convention(c) (CGDirectDisplayID) -> Bool).self)
        }
    }()
}

/// Displays by id, built once each and shared by every touch thread.
private final class DisplayCache: @unchecked Sendable {
    private let lock = NSLock()
    private var displays: [CGDirectDisplayID: Display] = [:]

    func display(for id: CGDirectDisplayID) -> Display? {
        lock.lock()
        defer { lock.unlock() }
        return displays[id]
    }

    func store(_ display: Display) {
        lock.lock()
        displays[display.id] = display
        lock.unlock()
    }

    func clear() {
        lock.lock()
        displays = [:]
        lock.unlock()
        CGDisplayRestoreColorSyncSettings()
    }
}
