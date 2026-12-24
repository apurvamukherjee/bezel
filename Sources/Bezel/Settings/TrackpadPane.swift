import ApplicationServices
import BezelCore
import SwiftUI

private typealias Key = Settings.Key

/// The trackpad is the control: click a part of it to change it, touch the real one to see where
/// your finger is. The drawing stays put while what is under it scrolls.
struct TrackpadPane: View {
    @State private var selection = TrackpadZone.edge(.right)
    @AppStorage(Key.bandWidth.rawValue) private var bandWidth = 6.0
    @AppStorage(Key.activeArea.rawValue) private var activeArea = ActiveArea.all
    @AppStorage(Key.activeFromTop.rawValue) private var activeFromTop = false

    var body: some View {
        VStack(spacing: 0) {
            TrackpadEditor(selection: $selection)
                .frame(height: 252)
                .padding(.horizontal, 20)
                .padding(.top, 6)
            Form {
                FirstRun(selection: $selection)
                switch selection {
                case .edge(let edge): EdgeInspector(edge: edge).id(edge)
                case .corner(let corner): CornerInspector(corner: corner).id(corner)
                }
                Section("Where slides start") {
                    LabeledContent("Edge width") {
                        Slider(value: $bandWidth, in: 3 ... 12, step: 0.5) { EmptyView() }
                        Text("\(bandWidth, specifier: "%.1f") mm").monospacedDigit().frame(width: 58, alignment: .trailing)
                    }
                    Picker("Left and right edges", selection: $activeArea) {
                        Text("The whole edge").tag(ActiveArea.all)
                        Text("Three quarters").tag(ActiveArea.threeQuarters)
                        Text("Half").tag(ActiveArea.half)
                        Text("A quarter").tag(ActiveArea.quarter)
                    }
                    if activeArea != .all {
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
}

/// The drawing, with a button over every edge and corner.
private struct TrackpadEditor: View {
    @Binding var selection: TrackpadZone
    @State private var plan = Plan(settings: PlanStore.shared.settings)

    var body: some View {
        GeometryReader { space in
            let (pad, scale) = TrackpadMapView.pad(in: space.size, inset: 6)
            ZStack(alignment: .topLeading) {
                LiveMap(plan: plan, selection: selection)
                ForEach(Edge.allCases, id: \.self) { edge in
                    zone(.edge(edge), "\(edge.title): \(plan.job(for: edge).title)", Self.hitArea(edge, pad, scale))
                }
                ForEach(Corner.allCases, id: \.self) { corner in
                    let square = TrackpadMapView.square(corner, in: pad, scale: scale)
                    zone(.corner(corner), corner.title, Self.flip(square, space.size.height))
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification).receive(on: RunLoop.main)) { _ in
            PlanStore.shared.reload()
            plan = Plan(settings: PlanStore.shared.settings)
        }
    }

    private func zone(_ zone: TrackpadZone, _ label: String, _ rect: CGRect) -> some View {
        Button { selection = zone } label: { Color.clear.contentShape(Rectangle()) }
            .buttonStyle(.plain)
            .focusable(false)
            .frame(width: rect.width, height: rect.height)
            .offset(x: rect.minX, y: rect.minY)
            .accessibilityLabel(label)
            .accessibilityAddTraits(selection == zone ? .isSelected : [])
    }

    /// The edge and its label, between the corners, in SwiftUI's top-left coordinates.
    private static func hitArea(_ edge: Edge, _ pad: CGRect, _ scale: CGFloat) -> CGRect {
        let corner = 15 * scale, deep = pad.height * 0.32, wide = pad.width * 0.3
        return switch edge {
        case .left: CGRect(x: pad.minX, y: pad.minY + corner, width: wide, height: pad.height - 2 * corner)
        case .right: CGRect(x: pad.maxX - wide, y: pad.minY + corner, width: wide, height: pad.height - 2 * corner)
        case .top: CGRect(x: pad.minX + corner, y: pad.minY, width: pad.width - 2 * corner, height: deep)
        case .bottom: CGRect(x: pad.minX + corner, y: pad.maxY - deep, width: pad.width - 2 * corner, height: deep)
        }
    }

    private static func flip(_ rect: CGRect, _ height: CGFloat) -> CGRect {
        CGRect(x: rect.minX, y: height - rect.maxY, width: rect.width, height: rect.height)
    }
}

/// The drawing itself. Apart from the editor, so a moving finger updates this and nothing else.
struct LiveMap: View {
    let plan: Plan
    var selection: TrackpadZone?
    private let live = LiveTrackpad.shared

    init(plan: Plan, selection: TrackpadZone? = nil) {
        self.plan = plan
        self.selection = selection
    }

    var body: some View {
        // A corner that fires lights up as if it had been chosen.
        Drawing(plan: plan, selection: flash ?? selection, sliding: live.sliding, fingers: live.fingers)
            .task(id: live.fired?.count) {
                guard let corner = live.fired?.corner else { return }
                flash = .corner(corner)
                try? await Task.sleep(for: .milliseconds(450))
                flash = nil
            }
            .accessibilityHidden(true)
    }

    @State private var flash: TrackpadZone?

    private struct Drawing: NSViewRepresentable {
        let plan: Plan
        let selection: TrackpadZone?
        let sliding: Edge?
        let fingers: [CGPoint]

        func makeNSView(context: Context) -> TrackpadMapView { TrackpadMapView(live: plan) }

        func updateNSView(_ view: TrackpadMapView, context: Context) {
            view.plan = plan
            view.selection = selection
            view.sliding = sliding
            view.fingers = fingers
        }
    }
}

private struct EdgeInspector: View {
    let edge: Edge
    @AppStorage private var job: EdgeJob
    @AppStorage(Key.reversedEdges.rawValue) private var reversed = 0
    @AppStorage(Key.bottomTaps.rawValue) private var bottomTaps = false

    init(edge: Edge) {
        self.edge = edge
        _job = AppStorage(wrappedValue: Settings().jobs[edge] ?? .nothing, Settings.jobKey(edge).rawValue)
    }

    var body: some View {
        Section(edge.title) {
            JobPicker(title: "Slide along it", edge: edge, job: Binding(get: { job }, set: { job = $0 ?? .nothing }))
            Text(job.detail).font(.callout).foregroundStyle(.secondary)
            if job != .nothing {
                Toggle("Reverse the direction", isOn: Binding {
                    EdgeSet(rawValue: UInt8(truncatingIfNeeded: reversed)).contains(EdgeSet(edge))
                } set: { on in
                    var edges = EdgeSet(rawValue: UInt8(truncatingIfNeeded: reversed))
                    if on { edges.insert(EdgeSet(edge)) } else { edges.remove(EdgeSet(edge)) }
                    reversed = Int(edges.rawValue)
                })
            }
            if edge == .bottom, job != .nothing {
                Toggle(isOn: $bottomTaps) {
                    Text("Tap it, too")
                    Text("Left third: previous track. Middle: play or pause. Right third: next track.")
                }
            }
        }
    }
}

private struct CornerInspector: View {
    let corner: Corner

    var body: some View {
        Section {
            CornerJobPicker("Double-tap", corner: corner, held: false)
            CornerJobPicker("Press and hold", corner: corner, held: true)
        } header: {
            Text(corner.title)
        } footer: {
            Text("Hold for about half a second, without pressing the trackpad down. You'll feel a tick.")
                .foregroundStyle(.secondary)
        }
    }
}
