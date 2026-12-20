import BezelCore
import SwiftUI

struct CornerRow: View {
    let corner: Corner
    @AppStorage private var action: String
    @AppStorage private var target: String

    init(corner: Corner) {
        self.corner = corner
        _action = AppStorage(wrappedValue: CornerAction.off.rawValue, Settings.cornerKey(corner).rawValue)
        _target = AppStorage(wrappedValue: "", Settings.targetKey(corner).rawValue)
    }

    var body: some View {
        Picker(title, selection: $action) {
            ForEach(CornerAction.allCases, id: \.self) { action in
                Text(action.title).tag(action.rawValue)
            }
        }
        .onChange(of: action) { target = "" }
        switch CornerAction(rawValue: action) {
        case .shortcut:
            TextField("Shortcut name", text: $target, prompt: Text("As in the Shortcuts app"))
        case .openLink:
            TextField("Link", text: $target, prompt: Text("github.com/notifications"))
        case .openApp:
            LabeledContent("App") {
                Button(target.isEmpty ? "Choose…" : FileManager.default.displayName(atPath: target)) { chooseApp() }
            }
        default:
            EmptyView()
        }
    }

    private func chooseApp() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        if panel.runModal() == .OK, let url = panel.url { target = url.path }
    }

    private var title: String {
        switch corner {
        case .topLeft: "Top left"
        case .topRight: "Top right"
        case .bottomLeft: "Bottom left"
        case .bottomRight: "Bottom right"
        }
    }
}

/// Apps in which Bezel leaves every edge and corner alone.
struct ExcludedApps: View {
    private static let key = Settings.Key.excludedApps.rawValue
    @State private var ids = UserDefaults.standard.stringArray(forKey: key) ?? []

    var body: some View {
        LabeledContent {
            Button("Add…") { add() }
        } label: {
            Text("Off in these apps")
            if ids.isEmpty { Text("None") }
        }
        ForEach(ids, id: \.self) { id in
            LabeledContent(name(of: id)) {
                Button("Remove") { save(ids.filter { $0 != id }) }
            }
        }
    }

    private func add() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = true
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        guard panel.runModal() == .OK else { return }
        let added = panel.urls.compactMap { Bundle(url: $0)?.bundleIdentifier }.filter { !ids.contains($0) }
        save(ids + added)
    }

    private func save(_ fresh: [String]) {
        ids = fresh
        UserDefaults.standard.set(fresh, forKey: Self.key)
    }

    private func name(of id: String) -> String {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: id).map { FileManager.default.displayName(atPath: $0.path) } ?? id
    }
}
