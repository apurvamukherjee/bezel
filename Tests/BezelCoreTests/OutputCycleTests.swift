import BezelCore
import Testing

@Test func cyclesAndWraps() {
    #expect(OutputCycle.next(after: 2, in: [1, 2, 3]) == 3)
    #expect(OutputCycle.next(after: 3, in: [1, 2, 3]) == 1)
    #expect(OutputCycle.next(after: 1, in: [1]) == 1)
}

@Test func startsOverWhenTheCurrentOutputIsGone() {
    #expect(OutputCycle.next(after: 9, in: [1, 2]) == 1)
    #expect(OutputCycle.next(after: nil, in: [4, 5]) == 4)
    #expect(OutputCycle.next(after: 1, in: [Int]()) == nil)
}

@Test func namesDevicesWithTheRightSymbol() {
    #expect(OutputCycle.symbol(.bluetooth, name: "Apurva's AirPods Pro") == "airpods.pro")
    #expect(OutputCycle.symbol(.bluetooth, name: "AirPods Max") == "airpods.max")
    #expect(OutputCycle.symbol(.bluetooth, name: "AirPods") == "airpods")
    #expect(OutputCycle.symbol(.bluetooth, name: "Beats Studio") == "beats.headphones")
    #expect(OutputCycle.symbol(.bluetooth, name: "WH-1000XM5") == "headphones")
    #expect(OutputCycle.symbol(.airPlay, name: "Kitchen HomePod") == "homepod.fill")
    #expect(OutputCycle.symbol(.builtIn, name: "MacBook Pro Speakers") == "laptopcomputer")
}
