import SwiftUI

/// The panes of the settings window, in sidebar order.
enum SettingsPane: String, CaseIterable, Identifiable {
    case general, edges, feel, corners, apps, more, about

    var id: String { rawValue }

    var title: String {
        switch self {
        case .general: "General"
        case .edges: "Edges"
        case .feel: "Feel"
        case .corners: "Corners"
        case .apps: "Apps"
        case .more: "More"
        case .about: "About"
        }
    }

    var symbol: String {
        switch self {
        case .general: "switch.2"
        case .edges: "rectangle.dashed"
        case .feel: "hand.tap"
        case .corners: "square.grid.2x2"
        case .apps: "app.badge"
        case .more: "ellipsis"
        case .about: "info"
        }
    }

    var blurb: String {
        switch self {
        case .general: "Bezel at a glance, and what it may do."
        case .edges: "Which edges work, and how they respond."
        case .feel: "Ticks, steps and the pointer while you slide."
        case .corners: "Double-tap a corner for an action."
        case .apps: "The top edge follows the app in front."
        case .more: "The media strip, Magic Mouse and windows."
        case .about: "Made for Macs that run all day."
        }
    }
}

/// The settings window: the brand and the panes on a graphite sidebar, the
/// chosen pane beside it. Reopens on the pane last viewed.
struct SettingsView: View {
    @AppStorage("settingsPane") private var selection = SettingsPane.general

    var body: some View {
        NavigationSplitView {
            VStack(alignment: .leading, spacing: 0) {
                BrandHeader().padding(.horizontal, 10)
                List(SettingsPane.allCases, selection: $selection) { pane in
                    Label {
                        Text(pane.title).foregroundStyle(.white)
                    } icon: {
                        PaneIcon(pane: pane)
                    }
                    .tag(pane)
                }
                .scrollContentBackground(.hidden)
                .listStyle(.sidebar)
            }
            .padding(.top, 30)
            .background(BrandBackground().ignoresSafeArea())
            .environment(\.colorScheme, .dark)
            .navigationSplitViewColumnWidth(min: 220, ideal: 220, max: 220)
            .toolbar(removing: .sidebarToggle)
        } detail: {
            VStack(spacing: 0) {
                PaneHeader(pane: selection)
                pane(selection)
                    .formStyle(.grouped)
                    .scrollContentBackground(.hidden)
            }
            .frame(minWidth: 500)
            .background(PaneBackground())
            .navigationTitle(selection.title)
        }
        .frame(minWidth: 740, minHeight: 600)
    }

    @ViewBuilder
    private func pane(_ pane: SettingsPane) -> some View {
        switch pane {
        case .general: GeneralPane()
        case .edges: EdgesPane()
        case .feel: FeelPane()
        case .corners: CornersPane()
        case .apps: AppsPane()
        case .more: MorePane()
        case .about: AboutPane()
        }
    }
}
