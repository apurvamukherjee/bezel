import SwiftUI

/// The panes of the settings window, in sidebar order.
enum SettingsPane: String, CaseIterable, Identifiable {
    case trackpad, apps, windows, feel, general, about

    var id: String { rawValue }

    var title: String {
        switch self {
        case .trackpad: "Trackpad"
        case .apps: "Apps"
        case .windows: "Windows"
        case .feel: "Feel"
        case .general: "General"
        case .about: "About"
        }
    }

    var symbol: String {
        switch self {
        case .trackpad: "rectangle.dashed"
        case .apps: "app.badge"
        case .windows: "macwindow"
        case .feel: "hand.tap"
        case .general: "switch.2"
        case .about: "info"
        }
    }

    var blurb: String {
        switch self {
        case .trackpad: "Click an edge or a corner to choose what it does."
        case .apps: "Different jobs for different apps, or none at all."
        case .windows: "Two fingers on a title bar move the window."
        case .feel: "What you see and feel while you slide."
        case .general: "Starting up, permission and your settings file."
        case .about: "Made for Macs that run all day."
        }
    }
}

/// The settings window: the brand and the panes on a graphite sidebar, the
/// chosen pane beside it. Reopens on the pane last viewed.
struct SettingsView: View {
    @AppStorage("settingsPane") private var selection = SettingsPane.trackpad

    var body: some View {
        HStack(spacing: 0) {
            Sidebar(selection: $selection)
            VStack(spacing: 0) {
                if selection != .about { PaneHeader(pane: selection) }
                pane(selection)
                    .formStyle(.grouped)
                    .scrollContentBackground(.hidden)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(PaneBackground().ignoresSafeArea())
        }
        // The window's size is fixed, and the panes run up under its title bar.
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .ignoresSafeArea()
    }

    @ViewBuilder
    private func pane(_ pane: SettingsPane) -> some View {
        switch pane {
        case .trackpad: TrackpadPane()
        case .apps: AppsPane()
        case .windows: WindowsPane()
        case .feel: FeelPane()
        case .general: GeneralPane()
        case .about: AboutPane()
        }
    }
}

/// The panes on graphite, in Light and Dark alike. The chosen one is lit like an edge of the
/// trackpad, not tinted with the accent colour.
private struct Sidebar: View {
    @Binding var selection: SettingsPane
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            BrandHeader()
            ForEach(SettingsPane.allCases) { pane in
                Button { selection = pane } label: { row(pane) }
                    .buttonStyle(.plain)
                    .focusable(false)
                    .accessibilityAddTraits(selection == pane ? .isSelected : [])
            }
            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.top, 44)
        .frame(width: 204)
        .frame(maxHeight: .infinity)
        .background(BrandBackground().ignoresSafeArea())
        .environment(\.colorScheme, .dark)
        .focusable()
        .focusEffectDisabled()
        .focused($focused)
        .onMoveCommand { direction in
            let panes = SettingsPane.allCases
            guard let index = panes.firstIndex(of: selection) else { return }
            if direction == .down { selection = panes[min(index + 1, panes.count - 1)] }
            if direction == .up { selection = panes[max(index - 1, 0)] }
        }
        .onAppear { focused = true }
    }

    private func row(_ pane: SettingsPane) -> some View {
        HStack(spacing: 9) {
            PaneIcon(pane: pane)
            Text(pane.title).fontWeight(selection == pane ? .semibold : .regular).foregroundStyle(.white)
            Spacer()
        }
        .padding(.horizontal, 8)
        .frame(height: 34)
        .background {
            if selection == pane {
                RoundedRectangle(cornerRadius: 9, style: .continuous).fill(.white.opacity(0.14))
                    .overlay(alignment: .leading) {
                        Capsule().fill(.white).frame(width: 3, height: 16).shadow(color: .white.opacity(0.8), radius: 4)
                    }
            }
        }
        .contentShape(Rectangle())
    }
}
