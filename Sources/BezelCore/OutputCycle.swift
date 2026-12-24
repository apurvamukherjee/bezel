/// How a sound output is connected, as far as its icon cares.
public enum AudioTransport: Sendable {
    case builtIn, headphoneJack, bluetooth, airPlay, display, usb, other
}

/// Picks the next sound output and the symbol that names it.
public enum OutputCycle {
    /// The device after `current`, wrapping; the first one when `current` isn't listed.
    public static func next<ID: Equatable>(after current: ID?, in devices: [ID]) -> ID? {
        guard let current, let index = devices.firstIndex(of: current) else { return devices.first }
        return devices[(index + 1) % devices.count]
    }

    /// An SF Symbol for the device. Bluetooth goes by name, the only hint of what it is.
    public static func symbol(_ transport: AudioTransport, name: String) -> String {
        switch transport {
        case .builtIn: return "laptopcomputer"
        case .headphoneJack: return "headphones"
        case .airPlay:
            let lower = name.lowercased()
            if lower.contains("homepod") { return "homepod.fill" }
            if lower.contains("apple tv") { return "appletv" }
            return "airplay.audio"
        case .display: return "display"
        case .usb: return "hifispeaker.fill"
        case .other: return "speaker.wave.2.fill"
        case .bluetooth:
            let lower = name.lowercased()
            if lower.contains("airpods max") { return "airpods.max" }
            if lower.contains("airpods pro") { return "airpods.pro" }
            if lower.contains("airpods") { return "airpods" }
            if lower.contains("beats") { return "beats.headphones" }
            return "headphones"
        }
    }
}
