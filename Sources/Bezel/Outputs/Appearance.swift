import Foundation

/// Light and Dark, switched the way System Settings does it.
enum Appearance {
    // A dlopen handle is immutable once returned; Swift just can't tell.
    nonisolated(unsafe) private static let skyLight = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY)

    static func toggle() {
        guard let read = dlsym(skyLight, "SLSGetAppearanceThemeLegacy"), let write = dlsym(skyLight, "SLSSetAppearanceThemeLegacy") else {
            Log.actions.error("this macOS has no appearance switch Bezel knows")
            return
        }
        let isDark = unsafeBitCast(read, to: (@convention(c) () -> Bool).self)
        let setDark = unsafeBitCast(write, to: (@convention(c) (Bool) -> Void).self)
        setDark(!isDark())
    }
}
