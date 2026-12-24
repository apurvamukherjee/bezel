import Testing
@testable import BezelCore

// The byte sequences below are the worked examples in VESA's DDC/CI standard.

@Test func setBrightnessTo50() {
    #expect(DDCPacket.set(0x10, 50) == [0x84, 0x03, 0x10, 0x00, 0x32, 0x9A])
}

@Test func getBrightness() {
    #expect(DDCPacket.get(0x10) == [0x82, 0x01, 0x10, 0xAC])
}

@Test func parseAReply() {
    let reply: [UInt8] = [0x6E, 0x88, 0x02, 0x00, 0x10, 0x00, 0x00, 0x64, 0x00, 0x2D, 0x00]
    let reading = DDCPacket.parse(reply, control: 0x10)
    #expect(reading?.current == 45)
    #expect(reading?.max == 100)
}

@Test func rejectAReplyForAnotherControl() {
    let reply: [UInt8] = [0x6E, 0x88, 0x02, 0x00, 0x12, 0x00, 0x00, 0x64, 0x00, 0x2D, 0x00]
    #expect(DDCPacket.parse(reply, control: 0x10) == nil)
}

@Test func rejectAnUnsupportedControl() {
    let reply: [UInt8] = [0x6E, 0x88, 0x02, 0x01, 0x10, 0x00, 0x00, 0x64, 0x00, 0x2D, 0x00]
    #expect(DDCPacket.parse(reply, control: 0x10) == nil)
}

@Test func vendorCodes() {
    #expect(DDCPacket.eisa("GSM") == 0x1E6D)
    #expect(DDCPacket.eisa("DEL") == 0x10AC)
    #expect(DDCPacket.eisa("gsm") == nil)
    #expect(DDCPacket.eisa("GS") == nil)
}
