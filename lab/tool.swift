import AppKit
// Lab only. dark 0|1 : switches the appearance.
let args = CommandLine.arguments
if args.count > 2, args[1] == "dark" {
    let h = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY)
    unsafeBitCast(dlsym(h, "SLSSetAppearanceThemeLegacy"), to: (@convention(c) (Bool) -> Void).self)(args[2] == "1")
}
if args.count > 1, args[1] == "size" { print(NSScreen.main?.frame ?? .zero) }
