import AppKit
import BezelCore
import SwiftUI

/// Chooses an edge's job, and records the keys when the job is the person's own.
/// With `inherits`, the first choice is to do what the edge does everywhere.
struct JobPicker: View {
    let title: String
    let edge: Edge
    var inherits: EdgeJob?
    @Binding var job: EdgeJob?

    /// What the menu can show: recorded keys all count as the one choice "Your own keys".
    private enum Choice: Hashable {
        case inherit, keys, job(EdgeJob)
    }

    var body: some View {
        Picker(selection: choice) {
            if let inherits { Text("Same as everywhere (\(inherits.title.lowercased(with: .current)))").tag(Choice.inherit) }
            Label(EdgeJob.nothing.title, systemImage: EdgeJob.nothing.symbol).tag(Choice.job(.nothing))
            ForEach(EdgeJob.families, id: \.self) { family in
                Divider()
                ForEach(family, id: \.self) { Label($0.title, systemImage: $0.symbol).tag(Choice.job($0)) }
            }
            Divider()
            Label("Your own keys", systemImage: "command").tag(Choice.keys)
        } label: {
            Text(title)
            if let job, inherits == nil { Text(job.detail) }
        }
        if case .keys(let back, let forward) = job {
            KeyRecorder(title: "Slide \(edge.forward)", combo: Binding(get: { forward }, set: { job = .keys(back: back, forward: $0) }))
            KeyRecorder(title: "Slide \(edge.back)", combo: Binding(get: { back }, set: { job = .keys(back: $0, forward: forward) }))
        }
    }

    private var choice: Binding<Choice> {
        Binding {
            guard let job else { return .inherit }
            return job.isKeys ? .keys : .job(job)
        } set: { choice in
            switch choice {
            case .inherit: job = nil
            case .keys: job = .keys(back: nil, forward: nil)
            case .job(let picked): job = picked
            }
        }
    }
}

/// Chooses what a corner does, and what it acts on.
struct CornerJobPicker: View {
    let title: String
    @AppStorage private var action: CornerAction
    @AppStorage private var target: String

    init(_ title: String, corner: Corner, held: Bool) {
        self.title = title
        let keys = Settings.cornerKeys(corner, held: held)
        _action = AppStorage(wrappedValue: .off, keys.action.rawValue)
        _target = AppStorage(wrappedValue: "", keys.target.rawValue)
    }

    var body: some View {
        Picker(title, selection: $action) {
            Label(CornerAction.off.title, systemImage: CornerAction.off.symbol).tag(CornerAction.off)
            ForEach(CornerAction.families, id: \.name) { family in
                Section(family.name) {
                    ForEach(family.actions, id: \.self) { Label($0.title, systemImage: $0.symbol).tag($0) }
                }
            }
        }
        .onChange(of: action) { target = "" }
        switch action {
        case .keys:
            KeyRecorder(title: "Keys", combo: Binding(get: { KeyCombo(rawValue: target) }, set: { target = $0?.rawValue ?? "" }))
        case .shortcut:
            TextField("Shortcut", text: $target, prompt: Text("Its name in the Shortcuts app"))
        case .openLink:
            TextField("Link", text: $target, prompt: Text("github.com/notifications"))
            if !target.isEmpty, AppContext.link(from: target) == nil {
                Text("That isn't a link yet. Try something like example.com.").font(.callout).foregroundStyle(.secondary)
            }
        case .openApp:
            LabeledContent("App") {
                Button(target.isEmpty ? "Choose…" : FileManager.default.displayName(atPath: target)) {
                    if let url = AppChooser.pick().first { target = url.path }
                }
            }
        default:
            EmptyView()
        }
    }
}

/// The open panel, set up for apps.
@MainActor
enum AppChooser {
    static func pick(several: Bool = false) -> [URL] {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = several
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        return panel.runModal() == .OK ? panel.urls : []
    }
}

/// Records a shortcut by pressing it. Escape stops without changing anything.
struct KeyRecorder: View {
    let title: String
    @Binding var combo: KeyCombo?
    @State private var monitor: Any?
    @State private var needsModifier = false

    var body: some View {
        LabeledContent {
            HStack(spacing: 6) {
                Button {
                    monitor == nil ? start() : stop()
                } label: {
                    Text(monitor != nil ? "Press the keys…" : combo?.display ?? "Record…")
                        .font(monitor == nil && combo != nil ? .system(.body, design: .rounded).weight(.medium) : .body)
                        .frame(minWidth: 92)
                }
                if combo != nil, monitor == nil {
                    Button("Clear", systemImage: "xmark.circle.fill") { combo = nil }
                        .labelStyle(.iconOnly).buttonStyle(.plain).foregroundStyle(.secondary)
                }
            }
        } label: {
            Text(title)
            if needsModifier { Text("Hold ⌘, ⌥ or ⌃ with a letter, so typing it still types it.") }
        }
        .onDisappear(perform: stop)
    }

    private func start() {
        needsModifier = false
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            let pressed = KeyCombo(event)
            if pressed == KeyCombo(53) {
                stop()
            } else if pressed.isUsable {
                combo = pressed
                stop()
            } else {
                needsModifier = true
            }
            return nil
        }
    }

    private func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        needsModifier = false
    }
}

private extension KeyCombo {
    init(_ event: NSEvent) {
        self.init(event.keyCode)
        if event.modifierFlags.contains(.control) { modifiers.insert(.control) }
        if event.modifierFlags.contains(.option) { modifiers.insert(.option) }
        if event.modifierFlags.contains(.shift) { modifiers.insert(.shift) }
        if event.modifierFlags.contains(.command) { modifiers.insert(.command) }
        // Arrows and F-keys carry the fn flag whether or not fn is held; only a letter's says something.
        if specialKeyName == nil, event.modifierFlags.contains(.function) { modifiers.insert(.function) }
    }
}
