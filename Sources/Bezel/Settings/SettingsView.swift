import ApplicationServices
import BezelCore
import ServiceManagement
import SwiftUI

struct SettingsView: View {
    typealias Key = Settings.Key

    @AppStorage(Key.enabled.rawValue) private var enabled = true
    @AppStorage(Key.edgeRight.rawValue) private var edgeRight = true
    @AppStorage(Key.edgeLeft.rawValue) private var edgeLeft = true
    @AppStorage(Key.edgeTop.rawValue) private var edgeTop = true
    @AppStorage(Key.edgeBottom.rawValue) private var edgeBottom = true
    @AppStorage(Key.swapSides.rawValue) private var swapSides = false
    @AppStorage(Key.bandWidth.rawValue) private var bandWidth = 6.0
    @AppStorage(Key.sensitivity.rawValue) private var sensitivity = 1.0
    @AppStorage(Key.activeArea.rawValue) private var activeArea = 0
    @AppStorage(Key.activeFromTop.rawValue) private var activeFromTop = false
    @AppStorage(Key.haptics.rawValue) private var haptics = HapticStrength.medium.rawValue
    @AppStorage(Key.preciseSliding.rawValue) private var preciseSliding = false
    @AppStorage(Key.pointerHold.rawValue) private var pointerHold = true
    @AppStorage(Key.palmRejection.rawValue) private var palmRejection = true
    @AppStorage(Key.requiredModifier.rawValue) private var requiredModifier = 0
    @AppStorage(Key.reverseSwipe.rawValue) private var reverseSwipe = false
    @AppStorage(Key.bottomTaps.rawValue) private var bottomTaps = false
    @AppStorage(Key.magicMouse.rawValue) private var magicMouse = false
    @AppStorage(Key.windowGestures.rawValue) private var windowGestures = false
    @AppStorage(Key.appEdges.rawValue) private var appEdges = true
    @AppStorage(Key.pauseInGames.rawValue) private var pauseInGames = true

    @State private var trusted = AXIsProcessTrusted()
    @State private var openAtLogin = SMAppService.mainApp.status == .enabled

    var body: some View {
        Form {
            Section {
                Toggle("Edges and corners on", isOn: $enabled)
                Toggle("Open at login", isOn: $openAtLogin)
                    .onChange(of: openAtLogin) { _, on in setOpenAtLogin(on) }
                if !trusted {
                    LabeledContent {
                        Button("Allow…") { Permissions.requestAccessibility(openSettings: true) }
                    } label: {
                        Text("Accessibility")
                        Text(Permissions.explanation)
                    }
                }
            }

            Section("Edges") {
                Toggle("Right edge: \(swapSides ? "brightness" : "volume")", isOn: $edgeRight)
                Toggle("Left edge: \(swapSides ? "volume" : "brightness")", isOn: $edgeLeft)
                Toggle("Top edge: keyboard light", isOn: $edgeTop)
                Toggle("Bottom edge: swipe to change track", isOn: $edgeBottom)
                Toggle("Swap left and right", isOn: $swapSides)
                LabeledContent("Edge width") {
                    Slider(value: $bandWidth, in: 3 ... 12, step: 0.5) { EmptyView() }
                    Text("\(bandWidth, specifier: "%.1f") mm").monospacedDigit().frame(width: 52, alignment: .trailing)
                }
                LabeledContent("Sensitivity") {
                    Slider(value: $sensitivity, in: 0.5 ... 2, step: 0.1) { EmptyView() }
                    Text("\(sensitivity, specifier: "%.1f")×").monospacedDigit().frame(width: 52, alignment: .trailing)
                }
                Picker("Side slides start in", selection: $activeArea) {
                    Text("The whole edge").tag(ActiveArea.all.rawValue)
                    Text("¾ of it").tag(ActiveArea.threeQuarters.rawValue)
                    Text("Half of it").tag(ActiveArea.half.rawValue)
                    Text("A quarter of it").tag(ActiveArea.quarter.rawValue)
                }
                if activeArea != ActiveArea.all.rawValue {
                    Picker("Measured from", selection: $activeFromTop) {
                        Text("The bottom").tag(false)
                        Text("The top").tag(true)
                    }
                    .pickerStyle(.segmented)
                }
            }

            Section("Feel") {
                Picker("Haptic ticks", selection: $haptics) {
                    Text("Off").tag(HapticStrength.off.rawValue)
                    Text("Light").tag(HapticStrength.light.rawValue)
                    Text("Medium").tag(HapticStrength.medium.rawValue)
                    Text("Strong").tag(HapticStrength.strong.rawValue)
                }
                .pickerStyle(.segmented)
                Toggle(isOn: $preciseSliding) {
                    Text("Precise sliding")
                    Text("Quarter steps all the time. Without it, hold ⇧⌥ while sliding.")
                }
                Toggle("Keep the pointer still while sliding", isOn: $pointerHold)
                Toggle(isOn: $palmRejection) {
                    Text("Ignore the trackpad just after typing")
                    Text("Stops a resting palm from changing anything.")
                }
                Picker("Only while holding", selection: $requiredModifier) {
                    Text("No key").tag(RequiredModifier.none.rawValue)
                    Text("fn").tag(RequiredModifier.fn.rawValue)
                    Text("⌥ Option").tag(RequiredModifier.option.rawValue)
                }
            }

            Section("Media strip") {
                Toggle("Reverse the swipe direction", isOn: $reverseSwipe)
                Toggle(isOn: $bottomTaps) {
                    Text("Tap the bottom edge")
                    Text("Left third: previous. Middle: play or pause. Right third: next.")
                }
            }

            Section("Apps") {
                Toggle(isOn: $appEdges) {
                    Text("Top edge follows the app")
                    Text("Switches tabs in browsers, zooms in Figma, Preview and Sketch, and seeks in IINA. "
                        + "Keyboard light everywhere else.")
                }
                Toggle("Pause while a game is in front", isOn: $pauseInGames)
                ExcludedApps()
            }

            Section {
                ForEach(Corner.allCases, id: \.self) { corner in
                    CornerRow(corner: corner)
                }
            } header: {
                Text("Corners")
            } footer: {
                Text("Double-tap a corner of the trackpad.").foregroundStyle(.secondary)
            }

            Section("More") {
                Toggle(isOn: $magicMouse) {
                    Text("Magic Mouse")
                    Text("Slide along its left or right side.")
                }
                Toggle(isOn: $windowGestures) {
                    Text("Snap windows")
                    Text("Swipe two fingers on a title bar: up fills the screen, sideways takes a half, "
                        + "diagonally a quarter, down restores.")
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 480)
        .frame(minHeight: 560)
        .onReceive(DistributedNotificationCenter.default().publisher(for: Notification.Name("com.apple.accessibility.api"))) { _ in
            Task {
                try? await Task.sleep(for: .milliseconds(500))
                trusted = AXIsProcessTrusted()
            }
        }
    }

    private func setOpenAtLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            Log.app.error("open at login: \(error.localizedDescription, privacy: .public)")
            openAtLogin = SMAppService.mainApp.status == .enabled
        }
    }
}

private struct CornerRow: View {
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
private struct ExcludedApps: View {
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
