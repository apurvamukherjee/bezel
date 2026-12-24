import Foundation

/// One contact as MultitouchSupport reports it. The layout is the framework's
/// C struct; `Multitouch.load` refuses to run if the size ever stops matching.
struct MTTouch {
    var frame: Int32
    var timestamp: Double
    var identifier: Int32
    var state: Int32
    var fingerID: Int32
    var handID: Int32
    var x: Float
    var y: Float
    var velocityX: Float
    var velocityY: Float
    var total: Float
    var pressure: Float
    var angle: Float
    var majorAxis: Float
    var minorAxis: Float
    var absoluteX: Float
    var absoluteY: Float
    var absoluteVelocityX: Float
    var absoluteVelocityY: Float
    var field14: Int32
    var field15: Int32
    var density: Float

    /// 3 is "make touch" and 4 "touching": the finger is on the glass.
    var isDown: Bool { state == 3 || state == 4 }
}

typealias MTDevice = UnsafeMutableRawPointer
/// Touches arrive as a raw pointer: a Swift struct can't appear in a C function type.
typealias MTFrameCallback = @convention(c) (
    MTDevice?, UnsafeMutableRawPointer?, Int32, Double, Int32, UnsafeMutableRawPointer?
) -> Void

/// The private MultitouchSupport and actuator calls, looked up at run time so a
/// macOS that drops one fails softly instead of refusing to launch.
struct Multitouch: @unchecked Sendable {
    let createList: @convention(c) () -> Unmanaged<CFArray>
    let register: @convention(c) (MTDevice, MTFrameCallback, UnsafeMutableRawPointer?) -> Void
    let unregister: @convention(c) (MTDevice, MTFrameCallback) -> Void
    let start: @convention(c) (MTDevice, Int32) -> Int32
    let stop: @convention(c) (MTDevice) -> Int32
    let isBuiltIn: @convention(c) (MTDevice) -> Bool
    let familyID: @convention(c) (MTDevice, UnsafeMutablePointer<Int32>) -> Int32
    let deviceID: @convention(c) (MTDevice, UnsafeMutablePointer<UInt64>) -> Int32
    let surface: @convention(c) (MTDevice, UnsafeMutablePointer<Int32>, UnsafeMutablePointer<Int32>) -> Int32
    let actuatorCreate: (@convention(c) (UInt64) -> Unmanaged<CFTypeRef>?)?
    let actuatorOpen: (@convention(c) (CFTypeRef) -> Int32)?
    let actuatorClose: (@convention(c) (CFTypeRef) -> Int32)?
    let actuate: (@convention(c) (CFTypeRef, Int32, UInt32, Float, Float) -> Int32)?

    static let shared: Multitouch? = load()

    private static func load() -> Multitouch? {
        guard MemoryLayout<MTTouch>.stride == 96,
              let handle = dlopen("/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport", RTLD_LAZY)
        else { return nil }
        func symbol<T>(_ name: String, _: T.Type) -> T? {
            dlsym(handle, name).map { unsafeBitCast($0, to: T.self) }
        }
        guard let createList = symbol("MTDeviceCreateList", (@convention(c) () -> Unmanaged<CFArray>).self),
              let register = symbol("MTRegisterContactFrameCallbackWithRefcon",
                                    (@convention(c) (MTDevice, MTFrameCallback, UnsafeMutableRawPointer?) -> Void).self),
              let unregister = symbol("MTUnregisterContactFrameCallback", (@convention(c) (MTDevice, MTFrameCallback) -> Void).self),
              let start = symbol("MTDeviceStart", (@convention(c) (MTDevice, Int32) -> Int32).self),
              let stop = symbol("MTDeviceStop", (@convention(c) (MTDevice) -> Int32).self),
              let isBuiltIn = symbol("MTDeviceIsBuiltIn", (@convention(c) (MTDevice) -> Bool).self),
              let familyID = symbol("MTDeviceGetFamilyID", (@convention(c) (MTDevice, UnsafeMutablePointer<Int32>) -> Int32).self),
              let deviceID = symbol("MTDeviceGetDeviceID", (@convention(c) (MTDevice, UnsafeMutablePointer<UInt64>) -> Int32).self),
              let surface = symbol("MTDeviceGetSensorSurfaceDimensions",
                                   (@convention(c) (MTDevice, UnsafeMutablePointer<Int32>, UnsafeMutablePointer<Int32>) -> Int32).self)
        else { return nil }
        return Multitouch(
            createList: createList, register: register, unregister: unregister, start: start, stop: stop,
            isBuiltIn: isBuiltIn, familyID: familyID, deviceID: deviceID, surface: surface,
            actuatorCreate: symbol("MTActuatorCreateFromDeviceID", (@convention(c) (UInt64) -> Unmanaged<CFTypeRef>?).self),
            actuatorOpen: symbol("MTActuatorOpen", (@convention(c) (CFTypeRef) -> Int32).self),
            actuatorClose: symbol("MTActuatorClose", (@convention(c) (CFTypeRef) -> Int32).self),
            actuate: symbol("MTActuatorActuate", (@convention(c) (CFTypeRef, Int32, UInt32, Float, Float) -> Int32).self)
        )
    }
}
