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
