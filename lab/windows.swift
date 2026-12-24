import CoreGraphics
import Foundation
// Prints "<id> <layer> <w>x<h> <x>,<y> <name>" for each window of the given process name.
let owner = CommandLine.arguments.dropFirst().first ?? "Bezel"
let list = CGWindowListCopyWindowInfo([.optionAll], kCGNullWindowID) as? [[String: Any]] ?? []
for w in list where (w[kCGWindowOwnerName as String] as? String) == owner {
    let b = w[kCGWindowBounds as String] as? [String: Double] ?? [:]
    print(w[kCGWindowNumber as String] ?? 0, w[kCGWindowLayer as String] ?? 0,
          "\(Int(b["Width"] ?? 0))x\(Int(b["Height"] ?? 0))", "\(Int(b["X"] ?? 0)),\(Int(b["Y"] ?? 0))",
          (w[kCGWindowIsOnscreen as String] as? Bool) == true ? "on" : "off", w[kCGWindowName as String] ?? "")
}
