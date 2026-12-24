import AppKit
import BezelCore

/// A pause that ends by itself. Kept in the preferences as the moment it ends, so quitting
/// or restarting the Mac in the middle neither ends it early nor leaves the edges off for good.
@MainActor
enum Pause {
    private static let key = "pausedUntil"
    /// The only timer Bezel ever sets, and only while paused.
    private static var resume: DispatchSourceTimer?

    static var end: Date? {
        let end = Date(timeIntervalSinceReferenceDate: UserDefaults.standard.double(forKey: key))
        return end > Date() ? end : nil
    }

    static func start(until end: Date) {
        UserDefaults.standard.set(end.timeIntervalSinceReferenceDate, forKey: key)
        apply()
    }

    static func cancel() {
        UserDefaults.standard.removeObject(forKey: key)
        apply()
    }

    /// Follows what is saved: at launch, and after every change.
    static func apply() {
        resume?.cancel()
        resume = nil
        PlanStore.shared.set(paused: end != nil)
        guard let end else { return }
        // Strict, or App Nap holds it back, and by the clock on the wall, so the pause ends on time across sleep.
        let timer = DispatchSource.makeTimerSource(flags: .strict, queue: .main)
        timer.setEventHandler { MainActor.assumeIsolated { cancel() } }
        timer.schedule(wallDeadline: .now() + end.timeIntervalSinceNow, leeway: .seconds(1))
        timer.activate()
        resume = timer
    }

    /// Eight in the morning, today if it is still to come.
    static var tomorrowMorning: Date? {
        Calendar.current.nextDate(after: Date(), matching: DateComponents(hour: 8), matchingPolicy: .nextTime)
    }
}
