import Foundation
import IOKit.pwr_mgt

/// Keeps the Mac and its display from dozing off. macOS holds the request, so it costs
/// nothing to leave on, and lets go of it by itself if Bezel quits.
@MainActor
enum KeepAwake {
    private static var assertion: IOPMAssertionID?

    static var isOn: Bool { assertion != nil }

    static func toggle() {
        if let held = assertion {
            IOPMAssertionRelease(held)
            assertion = nil
        } else {
            var id = IOPMAssertionID(0)
            let result = IOPMAssertionCreateWithName(
                kIOPMAssertPreventUserIdleDisplaySleep as CFString, IOPMAssertionLevel(kIOPMAssertionLevelOn),
                "Kept awake from Bezel" as CFString, &id
            )
            guard result == kIOReturnSuccess else {
                Log.actions.error("keep awake refused: \(result)")
                return
            }
            assertion = id
        }
        HUD.message(isOn ? "Staying awake" : "Sleeping as usual", symbol: isOn ? "cup.and.saucer.fill" : "moon.zzz.fill")
    }
}
