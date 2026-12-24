import CoreGraphics
import Testing
@testable import BezelCore

private let screen = CGRect(x: 0, y: 25, width: 1511, height: 920)

@Test func halvesCoverTheScreenWithoutAGap() {
    let left = SnapLayout.frame(for: .left, in: screen)!
    let right = SnapLayout.frame(for: .right, in: screen)!
    #expect(left.maxX == right.minX)
    #expect(left.width + right.width == screen.width)
    #expect(left.height == screen.height && right.height == screen.height)
}

@Test func quartersTileTheScreen() {
    let quarters = [SnapTarget.topLeft, .topRight, .bottomLeft, .bottomRight].map { SnapLayout.frame(for: $0, in: screen)! }
    #expect(quarters.map { $0.width * $0.height }.reduce(0, +) == screen.width * screen.height)
    #expect(quarters[0].minY == screen.minY)
    #expect(quarters[2].maxY == screen.maxY)
}

@Test func fillIsTheVisibleFrameAndRestoreIsNone() {
    #expect(SnapLayout.frame(for: .fill, in: screen) == screen)
    #expect(SnapLayout.frame(for: .restore, in: screen) == nil)
}

@Test func repeatedSideSwipesCycleHalfTwoThirdsThird() {
    let widths = (0 ..< 4).map { SnapLayout.frame(for: .right, in: screen, step: $0)!.width }
    #expect(widths == [755, 1007, 504, 755])
    #expect(SnapLayout.frame(for: .right, in: screen, step: 1)!.maxX == screen.maxX)
    #expect(SnapLayout.frame(for: .left, in: screen, step: 2)!.minX == screen.minX)
}

@Test func fillAgainCentresAColumn() {
    let column = SnapLayout.frame(for: .fill, in: screen, step: 1)!
    #expect(abs(column.midX - screen.midX) <= 1 && column.width == 1007)
    let ultrawide = CGRect(x: 0, y: 0, width: 3440, height: 1440)
    #expect(SnapLayout.frame(for: .fill, in: ultrawide, step: 1)!.width == 1147)
}

@Test func findsTheDisplayOnEachSide() {
    let laptop = CGRect(x: 0, y: 0, width: 1512, height: 982)
    let monitor = CGRect(x: 1512, y: -300, width: 2560, height: 1440)
    let above = CGRect(x: 0, y: -1080, width: 1920, height: 1080)
    #expect(SnapLayout.neighbour(of: laptop, toRight: true, among: [laptop, monitor, above]) == monitor)
    #expect(SnapLayout.neighbour(of: monitor, toRight: false, among: [laptop, monitor, above]) == laptop)
    #expect(SnapLayout.neighbour(of: laptop, toRight: false, among: [laptop, monitor, above]) == nil)
}
