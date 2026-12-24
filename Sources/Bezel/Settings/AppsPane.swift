import AppKit
import BezelCore
import SwiftUI

private typealias Key = Settings.Key

/// Where the trackpad differs from everywhere else.
struct AppsPane: View {
    @AppStorage(Key.appEdges.rawValue) private var followsApps = true
    @AppStorage(Key.pauseInGames.rawValue) private var pauseInGames = true
    @State private var rules = PlanStore.shared.settings.apps
    @State private var opened: String?

    var body: some View {
        Form {
            Section("Your apps") {
                if ids.isEmpty {
                    Text("Add an app to give its edges other jobs, or to leave the trackpad alone while it's in front.")
                        .foregroundStyle(.secondary)
                }
                ForEach(ids, id: \.self) { id in
                    RuleRow(id: id, rule: rules[id] ?? AppRule(), isOpen: Binding { opened == id } set: { opened = $0 ? id : nil })
                }
                addMenu
            }
            Section("Built in") {
                Toggle(isOn: $followsApps) {
                    Text("The top edge follows the app")
                    Text("Tabs in browsers, zoom in Figma, Preview and Sketch, seeking in IINA. Your own rules win over these.")
                }
                if followsApps, !known.isEmpty {
                    HStack(spacing: 8) {
                        ForEach(known, id: \.self) { id in
                            Image(nsImage: AppRules.app(id).icon).resizable().frame(width: 24, height: 24)
                                .help("\(AppRules.app(id).name): \((AppContext.presets[id] ?? .nothing).title.lowercased(with: .current))")
                        }
                        Text("on this Mac").font(.callout).foregroundStyle(.secondary)
                    }
                }
                Toggle(isOn: $pauseInGames) {
                    Text("Rest while a game is in front")
                    Text("Every edge and corner is left alone.")
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification).receive(on: RunLoop.main)) { _ in
            PlanStore.shared.reload()
            rules = PlanStore.shared.settings.apps
        }
    }

    private var ids: [String] {
        rules.keys.sorted { AppRules.app($0).name.localizedStandardCompare(AppRules.app($1).name) == .orderedAscending }
    }

    private var known: [String] { AppContext.presets.keys.filter { AppRules.app($0).isInstalled }.sorted() }

    /// The apps that are open, since the one someone has in mind usually is, and any other by hand.
    private var addMenu: some View {
        Menu("Add an App") {
            ForEach(running, id: \.self) { app in
                Button { add(app.bundleIdentifier.map { [$0] } ?? []) } label: {
                    if let icon = app.icon { Image(nsImage: icon) }
                    Text(app.localizedName ?? "App")
                }
            }
            Divider()
            Button("Choose…") { add(AppChooser.pick(several: true).compactMap { Bundle(url: $0)?.bundleIdentifier }) }
        }
        .fixedSize()
    }

    private var running: [NSRunningApplication] {
        NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular && $0.bundleIdentifier.map { rules[$0] == nil } == true }
            .sorted { ($0.localizedName ?? "").localizedStandardCompare($1.localizedName ?? "") == .orderedAscending }
    }

    private func add(_ ids: [String]) {
        AppRules.add(ids)
        opened = ids.last
    }
}

private struct RuleRow: View {
    let id: String
    let rule: AppRule
    @Binding var isOpen: Bool

    var body: some View {
        DisclosureGroup(isExpanded: $isOpen) {
            Toggle("Leave the trackpad alone", isOn: Binding { rule.rests } set: { on in AppRules.edit(id) { $0.rests = on } })
            if !rule.rests {
                ForEach([Edge.left, .right, .top, .bottom], id: \.self) { edge in
                    JobPicker(title: edge.title, edge: edge, inherits: everywhere(edge),
                              job: Binding { rule.jobs[edge] } set: { job in AppRules.edit(id) { $0.jobs[edge] = job } })
                }
            }
            HStack {
                Spacer()
                Button("Remove", role: .destructive) { AppRules.remove(id) }
            }
        } label: {
            HStack(spacing: 10) {
                Image(nsImage: AppRules.app(id).icon).resizable().frame(width: 28, height: 28)
                VStack(alignment: .leading, spacing: 1) {
                    Text(AppRules.app(id).name).fontWeight(.medium)
                    Text(summary).font(.callout).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { isOpen.toggle() }
        }
    }

    /// What the edge would do here without this rule.
    private func everywhere(_ edge: Edge) -> EdgeJob {
        var settings = PlanStore.shared.settings
        settings.apps = [:]
        return Plan(settings: settings, app: FrontApp(bundleID: id)).job(for: edge)
    }

    private var summary: String {
        if rule.rests { return "The trackpad is left alone" }
        let jobs = [Edge.left, .right, .top, .bottom].compactMap { edge in
            rule.jobs[edge].map { "\(edge.title.replacingOccurrences(of: " edge", with: "")): \($0.label.isEmpty ? $0.title : $0.label)" }
        }
        return jobs.isEmpty ? "The same as everywhere" : jobs.joined(separator: " · ")
    }
}
