import ApplicationServices
import BezelCore
import ServiceManagement
import SwiftUI

private typealias Key = Settings.Key

struct GeneralPane: View {
    @AppStorage(Key.enabled.rawValue) private var enabled = true
    @AppStorage("welcomeDone") private var welcomeDone = false
    @AppStorage(SlideCounter.key) private var slides = 0
    @AppStorage("cornersVisited") private var cornersVisited = false
    @State private var trusted = AXIsProcessTrusted()
    @State private var openAtLogin = SMAppService.mainApp.status == .enabled

    var body: some View {
        Form {
            if !welcomeDone {
                Section {
                    WelcomeCard(trusted: trusted, slid: slides > 0, cornersVisited: cornersVisited) { welcomeDone = true }
                }
            }
            Section { TrackpadPreview() }
            Section {
                Toggle(isOn: $enabled) {
                    Text("Edges and corners on")
                    Text("Bezel costs nothing while your fingers are away from the edges.")
                }
                Toggle("Open at login", isOn: $openAtLogin)
                    .onChange(of: openAtLogin) { _, on in setOpenAtLogin(on) }
            }
            Section("Permission") {
                LabeledContent {
                    if trusted {
                        Label("Allowed", systemImage: "checkmark.circle.fill").foregroundStyle(.secondary)
                    } else {
                        Button("Allow…") { Permissions.requestAccessibility(openSettings: true) }
                    }
                } label: {
                    Text("Accessibility")
                    Text(Permissions.explanation)
                }
            }
        }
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

struct EdgesPane: View {
    @AppStorage(Key.edgeRight.rawValue) private var edgeRight = true
    @AppStorage(Key.edgeLeft.rawValue) private var edgeLeft = true
    @AppStorage(Key.edgeTop.rawValue) private var edgeTop = true
    @AppStorage(Key.edgeBottom.rawValue) private var edgeBottom = true
    @AppStorage(Key.swapSides.rawValue) private var swapSides = false
    @AppStorage(Key.bandWidth.rawValue) private var bandWidth = 6.0
    @AppStorage(Key.sensitivity.rawValue) private var sensitivity = 1.0
    @AppStorage(Key.activeArea.rawValue) private var activeArea = 0
    @AppStorage(Key.activeFromTop.rawValue) private var activeFromTop = false

    var body: some View {
        Form {
            Section { TrackpadPreview() }
            Section("Edges") {
                Toggle("Right edge: \(swapSides ? "brightness" : "volume")", isOn: $edgeRight)
                Toggle("Left edge: \(swapSides ? "volume" : "brightness")", isOn: $edgeLeft)
                Toggle("Top edge: keyboard light", isOn: $edgeTop)
                Toggle("Bottom edge: swipe to change track", isOn: $edgeBottom)
                Toggle("Swap left and right", isOn: $swapSides)
            }
            Section("Response") {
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
        }
    }
}

struct FeelPane: View {
    @AppStorage(Key.haptics.rawValue) private var haptics = HapticStrength.medium.rawValue
    @AppStorage(Key.preciseSliding.rawValue) private var preciseSliding = false
    @AppStorage(Key.pointerHold.rawValue) private var pointerHold = true
    @AppStorage(Key.palmRejection.rawValue) private var palmRejection = true
    @AppStorage(Key.requiredModifier.rawValue) private var requiredModifier = 0

    var body: some View {
        Form {
            Section("Haptics") {
                Picker("Haptic ticks", selection: $haptics) {
                    Text("Off").tag(HapticStrength.off.rawValue)
                    Text("Light").tag(HapticStrength.light.rawValue)
                    Text("Medium").tag(HapticStrength.medium.rawValue)
                    Text("Strong").tag(HapticStrength.strong.rawValue)
                }
                .pickerStyle(.segmented)
            }
            Section("Sliding") {
                Toggle(isOn: $preciseSliding) {
                    Text("Precise sliding")
                    Text("Quarter steps all the time. Without it, hold ⇧⌥ while sliding.")
                }
                Toggle("Keep the pointer still while sliding", isOn: $pointerHold)
            }
            Section("Safety") {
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
        }
    }
}

struct CornersPane: View {
    @AppStorage("cornersVisited") private var cornersVisited = false

    var body: some View {
        Form {
            Section {
                ForEach(Corner.allCases, id: \.self) { corner in
                    CornerRow(corner: corner)
                }
            } footer: {
                Text("Double-tap a corner of the trackpad. A tap that lands on a corner never clicks what's under the pointer.")
                    .foregroundStyle(.secondary)
            }
        }
        .onAppear { cornersVisited = true }
    }
}

struct AppsPane: View {
    @AppStorage(Key.appEdges.rawValue) private var appEdges = true
    @AppStorage(Key.pauseInGames.rawValue) private var pauseInGames = true

    var body: some View {
        Form {
            Section {
                Toggle(isOn: $appEdges) {
                    Text("Top edge follows the app")
                    Text("Switches tabs in browsers, zooms in Figma, Preview and Sketch, and seeks in IINA. "
                        + "Keyboard light everywhere else.")
                }
            }
            Section("Resting") {
                Toggle("Pause while a game is in front", isOn: $pauseInGames)
                ExcludedApps()
            }
        }
    }
}

struct MorePane: View {
    /// macOS 15's own edge tiling, which fights snapping for the same window.
    private static var systemTilingOn: Bool {
        UserDefaults(suiteName: "com.apple.WindowManager")?.object(forKey: "EnableTilingByEdgeDrag") as? Bool ?? false
    }

    @AppStorage(Key.reverseSwipe.rawValue) private var reverseSwipe = false
    @AppStorage(Key.bottomTaps.rawValue) private var bottomTaps = false
    @AppStorage(Key.bottomApps.rawValue) private var bottomApps = false
    @AppStorage(Key.magicMouse.rawValue) private var magicMouse = false
    @AppStorage(Key.windowGestures.rawValue) private var windowGestures = false

    var body: some View {
        Form {
            Section("Bottom edge") {
                Picker("Sliding it", selection: $bottomApps) {
                    Text("Changes the track").tag(false)
                    Text("Switches apps").tag(true)
                }
                if bottomApps {
                    Text("Slide to step through the app switcher, lift to switch. Slide back to where you started to stay put.")
                        .font(.callout).foregroundStyle(.secondary)
                }
                Toggle("Reverse the slide direction", isOn: $reverseSwipe)
                Toggle(isOn: $bottomTaps) {
                    Text("Tap the bottom edge")
                    Text("Left third: previous. Middle: play or pause. Right third: next.")
                }
            }
            Section("Extras") {
                Toggle(isOn: $magicMouse) {
                    Text("Magic Mouse")
                    Text("Slide along its left or right side.")
                }
                Toggle(isOn: $windowGestures) {
                    Text("Snap windows")
                    Text("Swipe two fingers on a title bar: up fills the screen, sideways takes a half, "
                        + "diagonally a quarter, down restores. Swipe the same way again for ⅔ and ⅓; "
                        + "swipe further sideways to throw the window to the next display.")
                }
                if windowGestures, Self.systemTilingOn {
                    LabeledContent {
                        Button("Desktop & Dock…") {
                            if let url = URL(string: "x-apple.systempreferences:com.apple.Desktop-Settings.extension") {
                                NSWorkspace.shared.open(url)
                            }
                        }
                    } label: {
                        Label("macOS tiles windows dragged to an edge too", systemImage: "exclamationmark.triangle")
                        Text("Both can move the same window. Turn off \"Drag windows to screen edges to tile\" to leave snapping to bezel.")
                    }
                }
            }
        }
    }
}

struct AboutPane: View {
    private var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "dev"
        let build = info?["CFBundleVersion"] as? String
        return build.map { "\(short) (\($0))" } ?? short
    }

    var body: some View {
        VStack(spacing: 14) {
            Spacer()
            Image(nsImage: Brand.icon)
                .resizable()
                .frame(width: 132, height: 132)
                .shadow(color: .black.opacity(0.3), radius: 14, y: 8)
            VStack(spacing: 2) {
                Text("bezel").font(Brand.wordmark(54)).tracking(-2)
                Text("by Apurva").font(Brand.signature(21)).foregroundStyle(.secondary)
            }
            Text("Version \(version)").font(.callout).foregroundStyle(.secondary).monospacedDigit()
                .textSelection(.enabled)
            Text("The edges of your trackpad, turned into controls.\nNo timers, no polling, nothing running between touches.")
                .font(.callout)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            HStack(spacing: 10) {
                if let repo = URL(string: "https://github.com/apurvamukherjee/bezel") {
                    Link("GitHub", destination: repo).buttonStyle(.bordered)
                }
                if let releases = URL(string: "https://github.com/apurvamukherjee/bezel/releases") {
                    Link("Releases", destination: releases).buttonStyle(.bordered)
                }
            }
            .controlSize(.large)
            Spacer()
            Text("MIT License · © 2026 Apurva Mukherjee").font(.caption).foregroundStyle(.tertiary)
                .padding(.bottom, 16)
        }
        .frame(maxWidth: .infinity)
    }
}

/// Three steps for a first run, each ticking itself off: the permission (when
/// macOS reports the grant), a first slide (counted by the touch thread) and
/// a look at the corners. Skippable, and gone once done.
private struct WelcomeCard: View {
    let trusted: Bool
    let slid: Bool
    let cornersVisited: Bool
    let dismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Welcome to bezel").font(.system(size: 17, weight: .bold, design: .rounded))
                    Text("Three steps and your trackpad's edges are yours.").font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
                Button(trusted && slid ? "Done" : "Skip", action: dismiss).buttonStyle(.borderless)
            }
            step(1, done: trusted, title: "Allow Accessibility",
                 detail: "So bezel can press the volume and brightness keys for you.") {
                if !trusted { Button("Allow…") { Permissions.requestAccessibility(openSettings: true) } }
            }
            step(2, done: slid, title: "Slide the right edge of your trackpad",
                 detail: "Up and down, from the very edge. You'll feel a tick on each step.") { EmptyView() }
            step(3, done: cornersVisited, title: "Pick what your corners do",
                 detail: "Double-tap a corner for Mission Control, mute, an app or a link.") { EmptyView() }
        }
        .padding(.vertical, 4)
    }

    private func step(_ number: Int, done: Bool, title: String, detail: String,
                      @ViewBuilder trailing: () -> some View) -> some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                Circle().fill(done ? Color.primary : Color.primary.opacity(0.1)).frame(width: 24, height: 24)
                if done {
                    Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).foregroundStyle(.background)
                } else {
                    Text("\(number)").font(.system(size: 12, weight: .semibold, design: .rounded))
                }
            }
            .animation(.spring(duration: 0.35, bounce: 0.25), value: done)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).fontWeight(.medium).strikethrough(done, color: .secondary)
                Text(detail).font(.callout).foregroundStyle(.secondary)
            }
            Spacer()
            trailing()
        }
    }
}
