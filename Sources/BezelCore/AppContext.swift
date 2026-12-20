import Foundation

/// What the top edge does, given the app in front.
public enum TopEdgeMode: Sendable, Equatable {
    /// Keyboard light, everywhere without a preset.
    case backlight
    /// Previous and next tab.
    case tabs
    /// Zoom out and in.
    case zoom
    /// Seek back and forward.
    case seek
}

/// How the app in front changes the edges. Decided once per slide, never per frame.
public enum AppContext {
    // shortcut: a fixed table of well-known apps; make presets editable if people ask for their own.
    private static let presets: [String: TopEdgeMode] = [
        "com.apple.Safari": .tabs, "com.google.Chrome": .tabs, "company.thebrowser.Browser": .tabs,
        "org.mozilla.firefox": .tabs, "com.microsoft.edgemac": .tabs, "com.brave.Browser": .tabs,
        "com.vivaldi.Vivaldi": .tabs,
        "com.figma.Desktop": .zoom, "com.apple.Preview": .zoom, "com.bohemiancoding.sketch3": .zoom,
        "com.colliderli.iina": .seek,
    ]

    public static func topEdge(for bundleID: String?) -> TopEdgeMode {
        bundleID.flatMap { presets[$0] } ?? .backlight
    }

    /// Games carry `public.app-category.games` or one of its subcategories,
    /// such as `public.app-category.action-games`.
    public static func isGame(category: String?) -> Bool {
        guard let category else { return false }
        return category == "public.app-category.games"
            || category.hasPrefix("public.app-category.") && category.hasSuffix("-games")
    }

    /// The link a corner opens: what was typed, with `https://` added when no scheme was given.
    public static func link(from text: String) -> URL? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.contains(" ") else { return nil }
        let candidate = trimmed.contains("://") || trimmed.hasPrefix("mailto:") ? trimmed : "https://" + trimmed
        guard let url = URL(string: candidate), let scheme = url.scheme, !scheme.isEmpty else { return nil }
        if scheme == "http" || scheme == "https" { return url.host.map { _ in url } }
        return url
    }
}
