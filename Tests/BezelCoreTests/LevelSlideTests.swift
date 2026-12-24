import Foundation
import Testing
@testable import BezelCore

@Test func aLevelClimbsAndStopsAtTheTop() {
    var slide = LevelSlide(level: 0.9, resolution: 16)
    #expect(slide.move(by: 1) == .moved(steps: 1, ticks: true))
    // Less than a whole step is left, and it still counts as one.
    #expect(slide.move(by: 3) == .moved(steps: 1, ticks: true))
    #expect(slide.level == 1)
    #expect(slide.move(by: 1) == .blocked)
    #expect(slide.move(by: 1) == .none, "the end is felt once")
    #expect(slide.move(by: -1) == .moved(steps: -1, ticks: true))
    #expect(slide.move(by: 2) == .moved(steps: 1, ticks: true))
    #expect(slide.move(by: 1) == .blocked, "and again after leaving it")
}

@Test func wholeStepsStayWhole() {
    var slide = LevelSlide(level: 0, resolution: 16)
    for _ in 0 ..< 16 { #expect(slide.move(by: 1) == .moved(steps: 1, ticks: true)) }
    #expect(slide.level == 1)
}

@Test func aSmoothSlideTicksOnSixteenths() {
    var slide = LevelSlide(level: 0, resolution: 64, stepsPerTick: 4)
    let ticks = (0 ..< 64).map { _ in slide.move(by: 1) }.filter { $0 == .moved(steps: 1, ticks: true) }
    #expect(ticks.count == 16)
}

@Test func aDisplayCanGoBelowZero() {
    var slide = LevelSlide(level: 0.1, resolution: 16, lowest: -0.5)
    #expect(slide.move(by: -4) == .moved(steps: -4, ticks: true))
    #expect(abs(slide.level! + 0.15) < 1e-9)
}

@Test func anUnknownLevelNeverBlocks() {
    var slide = LevelSlide(level: nil, resolution: 16)
    for _ in 0 ..< 40 { #expect(slide.move(by: 1) == .moved(steps: 1, ticks: true)) }
}

@Test func slowThingsGetOnlyTheNewestValue() async {
    let sent = Sent()
    let slow = LatestWins<Int>(label: "test") { value in
        usleep(20_000)
        sent.add(value)
    }
    for value in 1 ... 200 { slow(value) }
    while sent.values.last != 200 { try? await Task.sleep(for: .milliseconds(5)) }
    #expect(sent.values.count <= 3, "\(sent.values)")
    // And it starts again after going quiet.
    slow(7)
    while sent.values.last != 7 { try? await Task.sleep(for: .milliseconds(5)) }
}

private final class Sent: @unchecked Sendable {
    private let lock = NSLock()
    private var all: [Int] = []

    func add(_ value: Int) { lock.withLock { all.append(value) } }
    var values: [Int] { lock.withLock { all } }
}
