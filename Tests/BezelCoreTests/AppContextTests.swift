import Foundation
import Testing
@testable import BezelCore

@Test func topEdgeFollowsKnownApps() {
    #expect(AppContext.topEdge(for: "com.apple.Safari") == .tabs)
    #expect(AppContext.topEdge(for: "com.figma.Desktop") == .zoom)
    #expect(AppContext.topEdge(for: "com.colliderli.iina") == .seek)
    #expect(AppContext.topEdge(for: "com.apple.Terminal") == .backlight)
    #expect(AppContext.topEdge(for: nil) == .backlight)
}

@Test func gamesAreRecognisedByCategory() {
    #expect(AppContext.isGame(category: "public.app-category.games"))
    #expect(AppContext.isGame(category: "public.app-category.action-games"))
    #expect(!AppContext.isGame(category: "public.app-category.developer-tools"))
    #expect(!AppContext.isGame(category: nil))
}

@Test func linksGetASchemeWhenTypedBare() {
    #expect(AppContext.link(from: "github.com/notifications")?.absoluteString == "https://github.com/notifications")
    #expect(AppContext.link(from: " https://example.com ")?.absoluteString == "https://example.com")
    #expect(AppContext.link(from: "raycast://extensions")?.scheme == "raycast")
    #expect(AppContext.link(from: "mailto:me@example.com")?.scheme == "mailto")
}

@Test func nonsenseIsNotALink() {
    #expect(AppContext.link(from: "") == nil)
    #expect(AppContext.link(from: "two words") == nil)
    #expect(AppContext.link(from: "https://") == nil)
}
