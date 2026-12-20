import BezelCore
import CoreAudio

/// Moves sound to the next output. The device list is read fresh on each tap
/// (well under a millisecond), so nothing listens or caches between taps.
enum OutputDevices {
    private struct Device {
        let id: AudioObjectID
        let name: String
        let transport: AudioTransport
        let usable: Bool
    }

    @MainActor static func switchToNext() {
        let current = defaultDevice(kAudioHardwarePropertyDefaultOutputDevice)
        // A virtual output (a recorder, a meeting app's driver) is skipped, but can still be left.
        let devices = allDevices().filter { $0.usable || $0.id == current }
        guard let nextID = OutputCycle.next(after: current, in: devices.map(\.id)),
              let next = devices.first(where: { $0.id == nextID }) else { return }
        if nextID != current {
            let alertsFollowed = defaultDevice(kAudioHardwarePropertyDefaultSystemOutputDevice) == current
            guard setDefault(kAudioHardwarePropertyDefaultOutputDevice, nextID) else {
                Log.actions.error("could not switch output to \(next.name, privacy: .public)")
                return
            }
            // Alerts move too, unless someone pinned them to a device of their own.
            if alertsFollowed, flag(nextID, kAudioDevicePropertyDeviceCanBeDefaultSystemDevice, kAudioObjectPropertyScopeOutput) {
                _ = setDefault(kAudioHardwarePropertyDefaultSystemOutputDevice, nextID)
            }
        }
        LevelHUD.shared.show(nil, symbol: OutputCycle.symbol(next.transport, name: next.name), on: nil, text: next.name)
    }

    private static func allDevices() -> [Device] {
        var address = property(kAudioHardwarePropertyDevices)
        var size = UInt32(0)
        let system = AudioObjectID(kAudioObjectSystemObject)
        guard AudioObjectGetPropertyDataSize(system, &address, 0, nil, &size) == noErr else { return [] }
        var ids = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(system, &address, 0, nil, &size, &ids) == noErr else { return [] }
        return ids.compactMap { id in
            var streams = property(kAudioDevicePropertyStreams, kAudioObjectPropertyScopeOutput)
            var streamSize = UInt32(0)
            guard AudioObjectGetPropertyDataSize(id, &streams, 0, nil, &streamSize) == noErr, streamSize > 0 else { return nil }
            let raw = value(id, kAudioDevicePropertyTransportType) ?? 0
            let transport = transport(raw, device: id)
            let usable = flag(id, kAudioDevicePropertyDeviceCanBeDefaultDevice, kAudioObjectPropertyScopeOutput)
                && !flag(id, kAudioDevicePropertyIsHidden)
                && raw != kAudioDeviceTransportTypeAggregate && raw != kAudioDeviceTransportTypeVirtual
            return Device(id: id, name: name(id) ?? "Output", transport: transport, usable: usable)
        }
    }

    private static func transport(_ raw: UInt32, device: AudioObjectID) -> AudioTransport {
        switch raw {
        case kAudioDeviceTransportTypeBuiltIn:
            // 'hdpn': the built-in output is the headphone jack right now.
            value(device, kAudioDevicePropertyDataSource, kAudioObjectPropertyScopeOutput) == 0x6864_706E ? .headphoneJack : .builtIn
        case kAudioDeviceTransportTypeBluetooth, kAudioDeviceTransportTypeBluetoothLE: .bluetooth
        case kAudioDeviceTransportTypeAirPlay: .airPlay
        case kAudioDeviceTransportTypeHDMI, kAudioDeviceTransportTypeDisplayPort, kAudioDeviceTransportTypeThunderbolt: .display
        case kAudioDeviceTransportTypeUSB: .usb
        default: .other
        }
    }

    private static func property(_ selector: AudioObjectPropertySelector,
                                 _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    }

    private static func value(_ id: AudioObjectID, _ selector: AudioObjectPropertySelector,
                              _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> UInt32? {
        var address = property(selector, scope)
        var result = UInt32(0)
        var size = UInt32(MemoryLayout<UInt32>.size)
        return AudioObjectGetPropertyData(id, &address, 0, nil, &size, &result) == noErr ? result : nil
    }

    private static func flag(_ id: AudioObjectID, _ selector: AudioObjectPropertySelector,
                             _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> Bool {
        (value(id, selector, scope) ?? 0) != 0
    }

    private static func name(_ id: AudioObjectID) -> String? {
        var address = property(kAudioObjectPropertyName)
        var name: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        guard AudioObjectGetPropertyData(id, &address, 0, nil, &size, &name) == noErr else { return nil }
        return name?.takeRetainedValue() as String?
    }

    private static func defaultDevice(_ selector: AudioObjectPropertySelector) -> AudioObjectID? {
        value(AudioObjectID(kAudioObjectSystemObject), selector)
    }

    private static func setDefault(_ selector: AudioObjectPropertySelector, _ device: AudioObjectID) -> Bool {
        var address = property(selector)
        var id = device
        return AudioObjectSetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil,
                                          UInt32(MemoryLayout<AudioObjectID>.size), &id) == noErr
    }
}
