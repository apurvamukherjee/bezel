import AppKit
import BezelCore
import os

/// The app in front, kept current by one notification per app switch so a
/// touch thread can read it at touch-down without asking AppKit.
enum FrontApp {
    struct State: Sendable {
        var bundleID: String?
        var isGame = false
    }

    private static let state = OSAllocatedUnfairLock(initialState: State())
    nonisolated(unsafe) private static var observer: NSObjectProtocol?

    static var current: State { state.withLock { $0 } }

    @MainActor static func start() {
        guard observer == nil else { return }
        update(NSWorkspace.shared.frontmostApplication)
        observer = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { note in
            update(note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)
        }
    }

    private static func update(_ app: NSRunningApplication?) {
        let category = app?.bundleURL.flatMap { Bundle(url: $0)?.object(forInfoDictionaryKey: "LSApplicationCategoryType") as? String }
        let fresh = State(bundleID: app?.bundleIdentifier, isGame: AppContext.isGame(category: category))
        state.withLock { $0 = fresh }
    }
}
