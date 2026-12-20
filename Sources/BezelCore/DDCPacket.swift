/// DDC/CI messages, as bytes on the wire after the display's I2C address.
/// Pure, so the framing is tested without a monitor.
public enum DDCPacket {
    /// The display's 7-bit I2C address and the host's sub-address.
    public static let address: UInt8 = 0x37
    public static let source: UInt8 = 0x51

    /// "Set VCP feature": `control` to `value`.
    public static func set(_ control: UInt8, _ value: UInt16) -> [UInt8] {
        frame([0x03, control, UInt8(value >> 8), UInt8(value & 0xFF)])
    }

    /// "Get VCP feature" for `control`.
    public static func get(_ control: UInt8) -> [UInt8] {
        frame([0x01, control])
    }

    /// The current and maximum value from a reply to `get`, or nil if it isn't one.
    public static func parse(_ reply: [UInt8], control: UInt8) -> (current: UInt16, max: UInt16)? {
        guard reply.count >= 10, reply[2] == 0x02, reply[3] == 0x00, reply[4] == control else { return nil }
        let max = UInt16(reply[6]) << 8 | UInt16(reply[7])
        let current = UInt16(reply[8]) << 8 | UInt16(reply[9])
        return max > 0 ? (min(current, max), max) : nil
    }

    /// A three-letter PNP vendor code ("GSM") as the 16-bit EISA id CoreGraphics reports.
    public static func eisa(_ code: String) -> UInt32? {
        let letters = Array(code.utf8)
        guard letters.count == 3, letters.allSatisfy({ (65 ... 90).contains($0) }) else { return nil }
        return letters.reduce(UInt32(0)) { ($0 << 5) | UInt32($1 - 64) }
    }

    /// Length byte, payload, and a checksum over the destination, source and every byte.
    private static func frame(_ payload: [UInt8]) -> [UInt8] {
        var packet = [0x80 | UInt8(payload.count)] + payload
        let checksum = packet.reduce((address << 1) ^ source) { $0 ^ $1 }
        packet.append(checksum)
        return packet
    }
}
