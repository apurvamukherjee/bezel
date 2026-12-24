import AppKit
import BezelCore
// Lab only: the cost of a touch frame through the whole of DeviceSession, in the release build.
enum Bench {
    static func run() {
        let surface = Vec2(142.7, 85.1)
        let session = DeviceSession(device: MTDevice.allocate(byteCount: 8, alignment: 8), surface: surface, deviceID: 0, isMouse: false)
        func time(_ name: String, _ count: Int32 = 1, _ point: (Int) -> (Float, Float)) {
            var best = Double.infinity
            for _ in 0 ..< 5 {
                var touch = MTTouch(frame: 0, timestamp: 0, identifier: 1, state: 4, fingerID: 1, handID: 1, x: 0.5, y: 0.5, velocityX: 0,
                                    velocityY: 0, total: 1, pressure: 0, angle: 0, majorAxis: 9, minorAxis: 8, absoluteX: 0, absoluteY: 0,
                                    absoluteVelocityX: 0, absoluteVelocityY: 0, field14: 0, field15: 0, density: 1)
                let frames = 400_000
                let elapsed = ContinuousClock().measure {
                    for frame in 0 ..< frames {
                        (touch.x, touch.y) = point(frame)
                        withUnsafeMutableBytes(of: &touch) { session.handle(touches: $0.baseAddress, count: 1, time: Double(frame) * 0.008) }
                    }
                }
                session.handle(touches: nil, count: 0, time: 1e9)
                let (s, a) = elapsed.components
                best = min(best, (Double(s) * 1e9 + Double(a) / 1e9) / Double(frames))
            }
            print("bench \(name): \(String(format: "%.1f", best)) ns per frame")
        }
        time("finger in the middle") { (0.3 + Float($0 % 500) * 0.0005, 0.5) }
        print("bench snapshot size", MemoryLayout<MTTouch>.size)
    }
}
