import Foundation

/// What Bezel knows about apps without being told.
public enum AppContext {
    /// Apps whose top edge has an obvious job. A rule of the person's own wins over these.
    public static let presets: [String: EdgeJob] = [
        "com.apple.Safari": .tabs, "com.google.Chrome": .tabs, "company.thebrowser.Browser": .tabs,
        "org.mozilla.firefox": .tabs, "com.microsoft.edgemac": .tabs, "com.brave.Browser": .tabs,
        "com.vivaldi.Vivaldi": .tabs, "com.operasoftware.Opera": .tabs, "app.zen-browser.zen": .tabs,
        "com.figma.Desktop": .zoom, "com.apple.Preview": .zoom, "com.bohemiancoding.sketch3": .zoom,
        "com.colliderli.iina": .arrows,
    ]

    public static func topEdge(for bundleID: String?) -> EdgeJob? { bundleID.flatMap { presets[$0] } }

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
