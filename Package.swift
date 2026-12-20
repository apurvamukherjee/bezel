// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Bezel",
    platforms: [.macOS(.v14)],
    targets: [
        // Pure gesture logic: no AppKit, so it runs in `swift test` and stays cheap to reason about.
        .target(name: "BezelCore"),
        .executableTarget(
            name: "Bezel",
            dependencies: ["BezelCore"],
            linkerSettings: [.unsafeFlags(["-Xlinker", "-dead_strip"])]
        ),
        .testTarget(name: "BezelCoreTests", dependencies: ["BezelCore"]),
    ]
)
