import AudioToolbox
import BezelCore
import CoreAudio

/// A sound device: its level, its mute switch and what it is. Every read is a fresh
/// question to CoreAudio, well under a millisecond, so nothing here is cached or listened to.
struct AudioDevice: Sendable, Equatable {
    enum Direction: Sendable {
        case input, output

        fileprivate var scope: AudioObjectPropertyScope {
            self == .input ? kAudioObjectPropertyScopeInput : kAudioObjectPropertyScopeOutput
        }
        fileprivate var selector: AudioObjectPropertySelector {
            self == .input ? kAudioHardwarePropertyDefaultInputDevice : kAudioHardwarePropertyDefaultOutputDevice
        }
    }

    let id: AudioObjectID
    let direction: Direction

    private init(id: AudioObjectID, direction: Direction) {
        self.id = id
        self.direction = direction
    }

    /// The device macOS plays through or records from.
    static func current(_ direction: Direction) -> AudioDevice? {
        guard let id: AudioObjectID = system(direction.selector), id != kAudioObjectUnknown else { return nil }
        return AudioDevice(id: id, direction: direction)
    }

    /// Every device sound can be sent to by hand, leaving out drivers such as a recorder's or a meeting app's.
    static func outputs(including current: AudioDevice?) -> [AudioDevice] {
        var address = Self.address(kAudioHardwarePropertyDevices)
        var size = UInt32(0)
        let system = AudioObjectID(kAudioObjectSystemObject)
        guard AudioObjectGetPropertyDataSize(system, &address, 0, nil, &size) == noErr else { return [] }
        var ids = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(system, &address, 0, nil, &size, &ids) == noErr else { return [] }
        return ids.map { AudioDevice(id: $0, direction: .output) }.filter { $0 == current || $0.isPickable }
    }

    // MARK: Level

    /// 0…1, or nil for a device whose level only its own knob can change, such as most HDMI monitors.
    var level: Double? {
        let value: Float32? = read(kAudioHardwareServiceDeviceProperty_VirtualMainVolume)
        return value.map(Double.init)
    }

    var canSetLevel: Bool { canSet(kAudioHardwareServiceDeviceProperty_VirtualMainVolume) }

    func setLevel(_ level: Double) {
        write(kAudioHardwareServiceDeviceProperty_VirtualMainVolume, Float32(min(max(level, 0), 1)))
        // As the volume keys do: turning it up is asking to hear it.
        if level > 0, isMuted == true { setMuted(false) }
    }

    /// Nil when the device has no mute switch.
    var isMuted: Bool? {
        let value: UInt32? = canSet(kAudioDevicePropertyMute) ? read(kAudioDevicePropertyMute) : nil
        return value.map { $0 != 0 }
    }

    func setMuted(_ muted: Bool) { write(kAudioDevicePropertyMute, UInt32(muted ? 1 : 0)) }

    // MARK: Identity

    var name: String {
        var address = Self.address(kAudioObjectPropertyName)
        var name: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        guard AudioObjectGetPropertyData(id, &address, 0, nil, &size, &name) == noErr, let name else { return "Output" }
        return name.takeRetainedValue() as String
    }

    var transport: AudioTransport {
        switch rawTransport {
        case kAudioDeviceTransportTypeBuiltIn:
            // 'hdpn': the built-in output is the headphone jack right now.
            (read(kAudioDevicePropertyDataSource) as UInt32?) == 0x6864_706E ? .headphoneJack : .builtIn
        case kAudioDeviceTransportTypeBluetooth, kAudioDeviceTransportTypeBluetoothLE: .bluetooth
        case kAudioDeviceTransportTypeAirPlay: .airPlay
        case kAudioDeviceTransportTypeHDMI, kAudioDeviceTransportTypeDisplayPort, kAudioDeviceTransportTypeThunderbolt: .display
        case kAudioDeviceTransportTypeUSB: .usb
        default: .other
        }
    }

    /// Makes this the output, taking alert sounds along unless they were pinned elsewhere.
    func makeOutput() -> Bool {
        let alertsFollow = Self.system(kAudioHardwarePropertyDefaultSystemOutputDevice) == Self.current(.output)?.id
        guard Self.setSystem(kAudioHardwarePropertyDefaultOutputDevice, id) else { return false }
        if alertsFollow, flag(kAudioDevicePropertyDeviceCanBeDefaultSystemDevice) {
            _ = Self.setSystem(kAudioHardwarePropertyDefaultSystemOutputDevice, id)
        }
        return true
    }

    private var rawTransport: UInt32 { Self.get(id, Self.address(kAudioDevicePropertyTransportType)) ?? 0 }

    private var isPickable: Bool {
        var streams = Self.address(kAudioDevicePropertyStreams, kAudioObjectPropertyScopeOutput)
        var size = UInt32(0)
        guard AudioObjectGetPropertyDataSize(id, &streams, 0, nil, &size) == noErr, size > 0 else { return false }
        let hidden: UInt32? = Self.get(id, Self.address(kAudioDevicePropertyIsHidden))
        return flag(kAudioDevicePropertyDeviceCanBeDefaultDevice) && (hidden ?? 0) == 0
            && rawTransport != kAudioDeviceTransportTypeAggregate && rawTransport != kAudioDeviceTransportTypeVirtual
    }

    // MARK: Properties

    /// What a CoreAudio property can hold here: something with no references in it.
    private typealias Number = ExpressibleByIntegerLiteral & BitwiseCopyable

    private static func address(_ selector: AudioObjectPropertySelector,
                                _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    }

    private static func get<T: Number>(_ id: AudioObjectID, _ address: AudioObjectPropertyAddress) -> T? {
        var address = address
        var value: T = 0
        var size = UInt32(MemoryLayout<T>.size)
        return AudioObjectGetPropertyData(id, &address, 0, nil, &size, &value) == noErr ? value : nil
    }

    private static func system(_ selector: AudioObjectPropertySelector) -> AudioObjectID? {
        get(AudioObjectID(kAudioObjectSystemObject), address(selector))
    }

    private static func setSystem(_ selector: AudioObjectPropertySelector, _ device: AudioObjectID) -> Bool {
        var address = address(selector)
        var id = device
        return AudioObjectSetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil,
                                          UInt32(MemoryLayout<AudioObjectID>.size), &id) == noErr
    }

    private func read<T: Number>(_ selector: AudioObjectPropertySelector) -> T? {
        Self.get(id, Self.address(selector, direction.scope))
    }

    private func flag(_ selector: AudioObjectPropertySelector) -> Bool { (read(selector) as UInt32? ?? 0) != 0 }

    private func canSet(_ selector: AudioObjectPropertySelector) -> Bool {
        var address = Self.address(selector, direction.scope)
        var settable = DarwinBoolean(false)
        return AudioObjectHasProperty(id, &address) && AudioObjectIsPropertySettable(id, &address, &settable) == noErr
            && settable.boolValue
    }

    private func write<T: BitwiseCopyable>(_ selector: AudioObjectPropertySelector, _ value: T) {
        var address = Self.address(selector, direction.scope)
        var value = value
        let status = AudioObjectSetPropertyData(id, &address, 0, nil, UInt32(MemoryLayout<T>.size), &value)
        if status != noErr { Log.actions.error("sound device refused a change: \(status)") }
    }
}
