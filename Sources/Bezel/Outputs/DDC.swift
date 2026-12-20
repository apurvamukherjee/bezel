import BezelCore
import CoreGraphics
import Foundation
import IOKit

/// DDC/CI over an Apple silicon display port: the monitor's own brightness,
/// the way its buttons change it. Timings follow MonitorControl (MIT); the
/// framing is `DDCPacket`, tested against the DDC/CI standard.
final class DDCPort: @unchecked Sendable {
    // Only used on `Display`'s write queue.
    private let service: CFTypeRef

    static let brightness: UInt8 = 0x10

    private typealias Write = @convention(c) (CFTypeRef, UInt32, UInt32, UnsafeMutableRawPointer, UInt32) -> IOReturn
    private typealias Read = @convention(c) (CFTypeRef, UInt32, UInt32, UnsafeMutableRawPointer, UInt32) -> IOReturn
    private typealias Create = @convention(c) (CFAllocator?, io_service_t) -> Unmanaged<CFTypeRef>?

    private static let calls: (create: Create, write: Write, read: Read)? = {
        let any = UnsafeMutableRawPointer(bitPattern: -2) // RTLD_DEFAULT: IOKit is already linked
        guard let create = dlsym(any, "IOAVServiceCreateWithService"),
              let write = dlsym(any, "IOAVServiceWriteI2C"),
              let read = dlsym(any, "IOAVServiceReadI2C") else { return nil }
        return (unsafeBitCast(create, to: Create.self), unsafeBitCast(write, to: Write.self), unsafeBitCast(read, to: Read.self))
    }()

    init?(entry: io_service_t) {
        guard let calls = Self.calls, let service = calls.create(kCFAllocatorDefault, entry)?.takeRetainedValue() else { return nil }
        self.service = service
    }

    /// Sets a VCP control. Sent twice, as many monitors miss the first.
    func write(_ control: UInt8, _ value: UInt16) -> Bool {
        var ok = false
        for _ in 0 ..< 2 {
            usleep(10_000)
            ok = send(DDCPacket.set(control, value)) || ok
        }
        return ok
    }

    /// Reads a VCP control: its current and maximum value.
    func read(_ control: UInt8) -> (current: UInt16, max: UInt16)? {
        guard let calls = Self.calls else { return nil }
        for _ in 0 ..< 3 {
            guard send(DDCPacket.get(control)) else { continue }
            usleep(50_000)
            var reply = [UInt8](repeating: 0, count: 11)
            guard calls.read(service, UInt32(DDCPacket.address), UInt32(DDCPacket.source), &reply, 11) == kIOReturnSuccess
            else { continue }
            if let reading = DDCPacket.parse(reply, control: control) { return reading }
        }
        return nil
    }

    private func send(_ packet: [UInt8]) -> Bool {
        guard let calls = Self.calls else { return false }
        var bytes = packet
        return calls.write(service, UInt32(DDCPacket.address), UInt32(DDCPacket.source), &bytes, UInt32(bytes.count)) == kIOReturnSuccess
    }

    /// The external display ports in the registry, each with the identity of
    /// the display behind it, in registry order.
    static func externalPorts() -> [(port: DDCPort, vendor: UInt32?, model: UInt32?, serial: UInt32?)] {
        var iterator: io_iterator_t = 0
        guard IORegistryEntryCreateIterator(IORegistryGetRootEntry(kIOMainPortDefault), kIOServicePlane,
                                            IOOptionBits(kIORegistryIterateRecursively), &iterator) == KERN_SUCCESS
        else { return [] }
        defer { IOObjectRelease(iterator) }
        var found: [(DDCPort, UInt32?, UInt32?, UInt32?)] = []
        var identity: (UInt32?, UInt32?, UInt32?) = (nil, nil, nil)
        while case let entry = IOIteratorNext(iterator), entry != 0 {
            defer { IOObjectRelease(entry) }
            var nameBuffer = [CChar](repeating: 0, count: 128)
            IORegistryEntryGetName(entry, &nameBuffer)
            let name = String(bytes: nameBuffer.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, encoding: .utf8) ?? ""
            // A framebuffer comes just before its display's AV service.
            if name.hasPrefix("AppleCLCD2") || name.hasPrefix("IOMobileFramebufferShim") || name == "dispext0" {
                identity = Self.identity(of: entry)
            } else if name == "DCPAVServiceProxy",
                      IORegistryEntryCreateCFProperty(entry, "Location" as CFString, kCFAllocatorDefault, 0)?
                          .takeRetainedValue() as? String == "External",
                      let port = DDCPort(entry: entry) {
                found.append((port, identity.0, identity.1, identity.2))
                identity = (nil, nil, nil)
            }
        }
        return found
    }

    private static func identity(of entry: io_service_t) -> (UInt32?, UInt32?, UInt32?) {
        guard let attributes = IORegistryEntryCreateCFProperty(entry, "DisplayAttributes" as CFString, kCFAllocatorDefault, 0)?
            .takeRetainedValue() as? [String: Any],
            let product = attributes["ProductAttributes"] as? [String: Any] else { return (nil, nil, nil) }
        let vendor = (product["ManufacturerID"] as? String).flatMap(DDCPacket.eisa)
        return (vendor, (product["ProductID"] as? NSNumber)?.uint32Value, (product["SerialNumber"] as? NSNumber)?.uint32Value)
    }

}
