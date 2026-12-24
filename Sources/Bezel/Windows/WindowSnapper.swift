import AppKit
import ApplicationServices
import BezelCore

/// Moves the window whose title bar is under the pointer when a two-finger
/// swipe ends. Accessibility calls can block on a busy app, so they all run
/// on one background queue with a short timeout; the touch thread only
/// hands events over.
final class WindowSnapper: @unchecked Sendable {
    static let shared = WindowSnapper()

    // Everything below is only touched on `queue`.
    private let queue = DispatchQueue(label: "bezel.windows", qos: .userInitiated)
    private var window: AXUIElement?
    private var screen: CGRect = .zero
    /// Every display's visible frame, taken once when a swipe begins.
    private var screens: [CGRect] = []
    private var previous: [CGWindowID: CGRect] = [:]
    /// Where bezel last put each window, so the same swipe again steps to the next size.
    private var placed: [CGWindowID: Placement] = [:]

    private struct Placement {
        let target: SnapTarget
        let step: Int
        var frame: CGRect
    }
    private let systemWide = AXUIElementCreateSystemWide()

    /// How far below a window's top edge still counts as its title bar, when the app reports no toolbar.
    private static let titleBarHeight: CGFloat = 32

    private init() {
        AXUIElementSetMessagingTimeout(systemWide, 0.25)
    }

    func handle(_ event: SwipeEvent) {
        switch event {
        case .began:
            guard let point = CGEvent(source: nil)?.location else { return }
            queue.async { [self] in
                window = titleBarWindow(at: point)
                guard window != nil else { return }
                EventGuard.scrolls.holdUntilReleased()
            }
        case .changed(let target):
            queue.async { [self] in
                guard window != nil else { return }
                let frame = target.flatMap { preview(for: $0) }
                DispatchQueue.main.async { MainActor.assumeIsolated { SnapPreview.shared.show(frame) } }
            }
        case .ended(let target):
            queue.async { [self] in
                guard let window else { return }
                self.window = nil
                if let target { snap(window, to: target) }
                EventGuard.scrolls.release(now: false)
                DispatchQueue.main.async { MainActor.assumeIsolated { SnapPreview.shared.show(nil) } }
            }
        case .cancelled:
            queue.async { [self] in
                guard window != nil else { return }
                window = nil
                EventGuard.scrolls.release(now: false)
                DispatchQueue.main.async { MainActor.assumeIsolated { SnapPreview.shared.show(nil) } }
            }
        }
    }

    /// Moves the window being worked in, as a corner does. Doing the same again steps the size, as a swipe does.
    func snapFront(to target: SnapTarget) {
        guard let app = NSWorkspace.shared.frontmostApplication?.processIdentifier else { return }
        queue.async { [self] in
            let element = AXUIElementCreateApplication(app)
            AXUIElementSetMessagingTimeout(element, 0.25)
            var focused: CFTypeRef?
            guard AXUIElementCopyAttributeValue(element, kAXFocusedWindowAttribute as CFString, &focused) == .success,
                  let focused, CFGetTypeID(focused) == AXUIElementGetTypeID() else { return }
            let window = focused as! AXUIElement // swiftlint:disable:this force_cast
            guard string(window, kAXSubroleAttribute) == kAXStandardWindowSubrole, let frame = frame(of: window) else { return }
            screen = visibleFrame(containing: frame)
            snap(window, to: target)
        }
    }

    /// The standard window whose title bar or toolbar holds `point`, if any.
    private func titleBarWindow(at point: CGPoint) -> AXUIElement? {
        var hit: AXUIElement?
        guard AXUIElementCopyElementAtPosition(systemWide, Float(point.x), Float(point.y), &hit) == .success,
              let hit else { return nil }
        var element: AXUIElement? = hit
        var inToolbar = false
        // Walk up to the window, noting whether the pointer was in its toolbar.
        for _ in 0 ..< 12 {
            guard let current = element else { return nil }
            let role = string(current, kAXRoleAttribute)
            if role == kAXToolbarRole { inToolbar = true }
            if role == kAXWindowRole {
                guard string(current, kAXSubroleAttribute) == kAXStandardWindowSubrole,
                      let frame = frame(of: current) else { return nil }
                guard inToolbar || point.y - frame.minY <= Self.titleBarHeight else { return nil }
                screen = visibleFrame(containing: frame)
                return current
            }
            element = parent(of: current)
        }
        return nil
    }

    private func preview(for target: SnapTarget) -> CGRect? {
        guard let window, let id = windowID(window), let current = frame(of: window) else { return nil }
        return plan(target, id: id, current: current)?.frame
    }

    /// Where `target` puts the window now: a repeat steps the size, a throw finds the next display.
    private func plan(_ target: SnapTarget, id: CGWindowID, current: CGRect) -> Placement? {
        switch target {
        case .restore:
            return previous[id].map { Placement(target: .restore, step: 0, frame: $0) }
        case .throwLeft, .throwRight:
            let toRight = target == .throwRight
            guard let next = SnapLayout.neighbour(of: screen, toRight: toRight, among: screens) else {
                return plan(toRight ? .right : .left, id: id, current: current)
            }
            // It lands on the side it came in from, so it reads as sliding across.
            let side: SnapTarget = toRight ? .left : .right
            return SnapLayout.frame(for: side, in: next).map { Placement(target: side, step: 0, frame: $0) }
        default:
            var step = 0
            if let last = placed[id], last.target == target, Self.close(last.frame, current) {
                step = (last.step + 1) % SnapLayout.steps(for: target)
            }
            return SnapLayout.frame(for: target, in: screen, step: step).map { Placement(target: target, step: step, frame: $0) }
        }
    }

    private func snap(_ window: AXUIElement, to target: SnapTarget) {
        guard let id = windowID(window), let current = frame(of: window),
              var placement = plan(target, id: id, current: current) else { return }
        if target == .restore {
            previous[id] = nil
            placed[id] = nil
        } else if previous[id] == nil {
            previous[id] = current
        }
        set(window, frame: placement.frame)
        if !screen.intersects(placement.frame) {
            // Moving to another display can leave the size short; Loop checks again a moment later.
            usleep(25_000)
            if let landed = frame(of: window), !Self.close(landed, placement.frame) { set(window, frame: placement.frame) }
        }
        guard target != .restore else { return }
        // Apps round sizes to their own steps, so remember where the window really went.
        placement.frame = frame(of: window) ?? placement.frame
        placed[id] = placement
    }

    private static func close(_ lhs: CGRect, _ rhs: CGRect) -> Bool {
        abs(lhs.minX - rhs.minX) <= 2 && abs(lhs.minY - rhs.minY) <= 2
            && abs(lhs.width - rhs.width) <= 2 && abs(lhs.height - rhs.height) <= 2
    }

    /// Size, then position, then size again: a window that couldn't grow in place
    /// can after it has moved. Enhanced UI is paused, as some apps animate or ignore
    /// frame changes while it is on.
    private func set(_ window: AXUIElement, frame: CGRect) {
        var pid: pid_t = 0
        AXUIElementGetPid(window, &pid)
        let app = AXUIElementCreateApplication(pid)
        // The timeout is per element: without it a hung app holds the queue for six seconds.
        AXUIElementSetMessagingTimeout(app, 0.25)
        let enhanced = bool(app, "AXEnhancedUserInterface")
        if enhanced { AXUIElementSetAttributeValue(app, "AXEnhancedUserInterface" as CFString, kCFBooleanFalse) }
        defer { if enhanced { AXUIElementSetAttributeValue(app, "AXEnhancedUserInterface" as CFString, kCFBooleanTrue) } }
        var size = frame.size, origin = frame.origin
        guard let sizeValue = AXValueCreate(.cgSize, &size), let originValue = AXValueCreate(.cgPoint, &origin) else { return }
        AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, sizeValue)
        AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, originValue)
        AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, sizeValue)
    }

    /// The visible frame of the screen holding most of `frame`, in Accessibility's top-left coordinates.
    private func visibleFrame(containing frame: CGRect) -> CGRect {
        let screens = DispatchQueue.main.sync { NSScreen.screens.map { ($0.frame, $0.visibleFrame) } }
        // Accessibility's origin is the primary display's top-left corner.
        guard let primaryTop = screens.first?.0.maxY else { return frame }
        let flipped = screens.map { full, visible in
            (CGRect(x: full.minX, y: primaryTop - full.maxY, width: full.width, height: full.height),
             CGRect(x: visible.minX, y: primaryTop - visible.maxY, width: visible.width, height: visible.height))
        }
        self.screens = flipped.map(\.1)
        let best = flipped.max { lhs, rhs in
            let a = lhs.0.intersection(frame), b = rhs.0.intersection(frame)
            return a.width * a.height < b.width * b.height
        }
        return best?.1 ?? frame
    }

    private func string(_ element: AXUIElement, _ attribute: String) -> String? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success else { return nil }
        return value as? String
    }

    private func bool(_ element: AXUIElement, _ attribute: String) -> Bool {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success else { return false }
        return (value as? Bool) == true
    }

    private func parent(of element: AXUIElement) -> AXUIElement? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXParentAttribute as CFString, &value) == .success,
              let value, CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return (value as! AXUIElement) // swiftlint:disable:this force_cast
    }

    private func frame(of element: AXUIElement) -> CGRect? {
        var position: CFTypeRef?, size: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXPositionAttribute as CFString, &position) == .success,
              AXUIElementCopyAttributeValue(element, kAXSizeAttribute as CFString, &size) == .success,
              let position, let size else { return nil }
        var origin = CGPoint.zero, extent = CGSize.zero
        // swiftlint:disable force_cast
        guard AXValueGetValue(position as! AXValue, .cgPoint, &origin),
              AXValueGetValue(size as! AXValue, .cgSize, &extent) else { return nil }
        // swiftlint:enable force_cast
        return CGRect(origin: origin, size: extent)
    }

    private func windowID(_ window: AXUIElement) -> CGWindowID? {
        var id: CGWindowID = 0
        return Self.getWindow?(window, &id) == .success ? id : nil
    }

    /// The window server id behind an Accessibility window, used to remember where it was.
    private static let getWindow: (@convention(c) (AXUIElement, UnsafeMutablePointer<CGWindowID>) -> AXError)? = {
        let any = UnsafeMutableRawPointer(bitPattern: -2)
        return dlsym(any, "_AXUIElementGetWindow").map {
            unsafeBitCast($0, to: (@convention(c) (AXUIElement, UnsafeMutablePointer<CGWindowID>) -> AXError).self)
        }
    }()
}
