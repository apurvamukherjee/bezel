import ApplicationServices
import BezelCore
import SwiftUI

/// What sits above the settings until it isn't needed: three steps on a first run, what changed
/// after an update, or a reminder that macOS is still holding some jobs back.
struct FirstRun: View {
    /// The version whose news was last read. A new install has read them all.
    static let newsKey = "newsRead"
    static let news = 4

    @Binding var selection: TrackpadZone
    @AppStorage("welcomeDone") private var welcomeDone = false
    @AppStorage(newsKey) private var newsRead = 0
    @AppStorage(SlideCounter.key) private var slides = 0
    @State private var trusted = AXIsProcessTrusted()
    @State private var choseCorner = false

    var body: some View {
        Group {
            if !welcomeDone {
                Section { welcome }
            } else if newsRead < Self.news {
                Section { WhatsNew { newsRead = Self.news } }
            } else if !trusted {
                Section { reminder }
            }
        }
        .onChange(of: selection) { _, zone in if case .corner = zone { choseCorner = true } }
        .onAccessibilityChange { trusted = $0 }
    }

    private var welcome: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("Welcome to bezel").font(.system(size: 17, weight: .bold, design: .rounded))
                Spacer()
                Button(slides > 0 && trusted ? "Done" : "Skip") { finish() }.buttonStyle(.borderless)
            }
            Step(1, done: slides > 0, "Slide the right edge of your trackpad",
                 "One finger, up and down, from the very edge. The drawing above shows where it is.")
            Step(2, done: trusted, "Allow Accessibility",
                 "So bezel can press keys for you: tracks, tabs, apps and most corners need it.") {
                if !trusted { Button("Allow…") { Permissions.requestAccessibility(openSettings: true) } }
            }
            Step(3, done: choseCorner, "Pick what a corner does", "Click one in the drawing. Double-tap it on the trackpad to use it.") {
                if !choseCorner { Button("Show me") { selection = .corner(.bottomRight) } }
            }
        }
        .padding(.vertical, 4)
    }

    private var reminder: some View {
        LabeledContent {
            Button("Allow…") { Permissions.requestAccessibility(openSettings: true) }
        } label: {
            Label("Some jobs are waiting for Accessibility", systemImage: "hand.raised.fill")
            Text("Volume, brightness and the keyboard light work now. Tracks, tabs, apps and most corners need it.")
        }
    }

    private func finish() {
        welcomeDone = true
        newsRead = Self.news
    }
}

/// One step of the first run, which ticks itself off.
private struct Step<Trailing: View>: View {
    private let number: Int
    private let done: Bool
    private let title: String
    private let detail: String
    private let trailing: Trailing

    init(_ number: Int, done: Bool, _ title: String, _ detail: String, @ViewBuilder trailing: () -> Trailing = { EmptyView() }) {
        self.number = number
        self.done = done
        self.title = title
        self.detail = detail
        self.trailing = trailing()
    }

    var body: some View {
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
                Text(title).fontWeight(.medium)
                Text(detail).font(.callout).foregroundStyle(.secondary)
            }
            Spacer()
            trailing
        }
        .accessibilityElement(children: .contain)
        .accessibilityValue(done ? "Done" : "To do")
    }
}

/// Shown once after an update, with the one thing worth trying on the spot.
private struct WhatsNew: View {
    let dismiss: () -> Void
    @AppStorage(Settings.Key.levelDisplay.rawValue) private var display = LevelDisplay.system

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("New in bezel").font(.system(size: 17, weight: .bold, design: .rounded))
                Spacer()
                Button("Got It", action: dismiss).buttonStyle(.borderless)
            }
            line("rectangle.dashed", "Any job on any edge", "Click the drawing above. Corners can be held as well as double-tapped.")
            line("app.badge", "Rules for each app", "Undo on an edge in one app, tabs in another, nothing at all in a third.")
            HStack(alignment: .top) {
                line("rectangle.righthalf.inset.filled", "Levels on the edge of the screen",
                     "The display's own border swells beside your finger.")
                Button(display == .edge ? "Show It" : "Turn On") {
                    display = .edge
                    PlanStore.shared.reload()
                    LevelDemo.play()
                }
            }
        }
        .padding(.vertical, 4)
    }

    private func line(_ symbol: String, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol).font(.system(size: 14, weight: .semibold)).frame(width: 24, height: 20)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).fontWeight(.medium)
                Text(detail).font(.callout).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
    }
}

/// Shows a level the way a slide would, without changing any: for trying a style out.
@MainActor
enum LevelDemo {
    private static var task: Task<Void, Never>?

    static func play() {
        task?.cancel()
        task = Task {
            for step in 0 ... 40 {
                // Eases out, as a finger does.
                let t = Double(step) / 40
                HUD.level(0.3 + 0.45 * (1 - pow(1 - t, 3)), of: .volume, at: .right, on: nil, held: false)
                try? await Task.sleep(for: .milliseconds(16))
                if Task.isCancelled { return }
            }
        }
    }
}

extension View {
    /// Runs `action` with the new state a moment after Accessibility is allowed or taken away.
    func onAccessibilityChange(_ action: @escaping @MainActor (Bool) -> Void) -> some View {
        onReceive(DistributedNotificationCenter.default().publisher(for: Permissions.changed).receive(on: RunLoop.main)) { _ in
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(Permissions.settleTime))
                action(AXIsProcessTrusted())
            }
        }
    }
}
