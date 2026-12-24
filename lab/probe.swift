import AppKit
import CoreAudio
import IOKit
func has(_ path: String, _ names: [String]) {
    let h = dlopen(path, RTLD_LAZY)
    print(path.split(separator: "/").last ?? "", h == nil ? "MISSING" : "loaded", names.map { "\($0)=\(dlsym(h, $0) != nil)" }.joined(separator: " "))
}
has("/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport", ["MTDeviceCreateList", "MTActuatorActuate"])
has("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", ["DisplayServicesSetBrightness", "DisplayServicesGetBrightness", "DisplayServicesCanChangeBrightness"])
has("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", ["SLSSetAppearanceThemeLegacy", "SLSGetAppearanceThemeLegacy"])
has("/System/Library/PrivateFrameworks/CoreBrightness.framework/CoreBrightness", [])
if let c = NSClassFromString("KeyboardBrightnessClient") as? NSObject.Type {
    var n: UInt32 = 0
    if let m = class_copyMethodList(c, &n) { for i in 0..<Int(n) { print("  KBC", NSStringFromSelector(method_getName(m[i])), String(cString: method_getTypeEncoding(m[i])!)) } }
    let o = c.init()
    print("  ids", (o.perform(NSSelectorFromString("copyKeyboardBacklightIDs"))?.takeRetainedValue() as Any?) ?? "nil")
}
for s in NSScreen.screens { print("screen", s.frame, s.visibleFrame, s.backingScaleFactor, s.safeAreaInsets.top, s.localizedName) }
var a = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDevices, mScope: kAudioObjectPropertyScopeGlobal, mElement: 0)
var size: UInt32 = 0
AudioObjectGetPropertyDataSize(1, &a, 0, nil, &size)
print("audio devices", size / 4)
print("trusted", AXIsProcessTrusted(), "screen", CGPreflightScreenCaptureAccess())
