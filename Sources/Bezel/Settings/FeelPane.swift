import BezelCore
import SwiftUI

private typealias Key = Settings.Key

struct FeelPane: View {
    @AppStorage(Key.levelDisplay.rawValue) private var display = LevelDisplay.system
    @AppStorage(Key.haptics.rawValue) private var haptics = HapticStrength.medium
    @AppStorage(Key.sensitivity.rawValue) private var sensitivity = 1.0
    @AppStorage(Key.preciseSliding.rawValue) private var preciseSliding = false
    @AppStorage(Key.pointerHold.rawValue) private var pointerHold = true
    @AppStorage(Key.palmRejection.rawValue) private var palmRejection = true
    @AppStorage(Key.requiredModifier.rawValue) private var requiredModifier = RequiredModifier.none

    var body: some View {
        Form {
            Section {
                HStack(spacing: 16) {
                    DisplayChoice(style: .system, name: "macOS", detail: "Exactly as the keys do it", chosen: $display)
                    DisplayChoice(style: .edge, name: "Edge of the screen", detail: "Beside your finger, and smoother", chosen: $display)
                }
                .padding(.vertical, 6)
            } header: {
                Text("Where levels appear")
            }
            Section("Sliding") {
                LabeledContent("Sensitivity") {
                    Slider(value: $sensitivity, in: 0.5 ... 2, step: 0.1) { EmptyView() }
                    Text("\(sensitivity, specifier: "%.1f")×").monospacedDigit().frame(width: 58, alignment: .trailing)
                }
                Toggle(isOn: $preciseSliding) {
                    Text("Precise sliding")
                    Text("Quarter steps all the time. Without it, hold ⇧⌥ while sliding.")
                }
                Toggle("Keep the pointer still while sliding", isOn: $pointerHold)
                Picker("Haptic ticks", selection: $haptics) {
                    Text("Off").tag(HapticStrength.off)
                    Text("Light").tag(HapticStrength.light)
                    Text("Medium").tag(HapticStrength.medium)
                    Text("Strong").tag(HapticStrength.strong)
                }
                .pickerStyle(.segmented)
            }
            Section("Safety") {
                Toggle(isOn: $palmRejection) {
                    Text("Ignore the trackpad just after typing")
                    Text("Stops a resting palm from changing anything.")
                }
                Picker("Only while holding", selection: $requiredModifier) {
                    Text("No key").tag(RequiredModifier.none)
                    Text("fn").tag(RequiredModifier.fn)
                    Text("⌥ Option").tag(RequiredModifier.option)
                }
            }
        }
    }
}

/// A small screen showing where the level appears. Choosing one plays it for real.
private struct DisplayChoice: View {
    let style: LevelDisplay
    let name: String
    let detail: String
    @Binding var chosen: LevelDisplay

    var body: some View {
        Button {
            chosen = style
            PlanStore.shared.reload()
            if style == .edge { LevelDemo.play() }
        } label: {
            VStack(spacing: 8) {
                picture
                    .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .strokeBorder(isChosen ? Color.primary : Color.primary.opacity(0.12), lineWidth: isChosen ? 2.5 : 1))
                VStack(spacing: 1) {
                    Text(name).fontWeight(isChosen ? .semibold : .regular)
                    Text(detail).font(.callout).foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(name). \(detail)")
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }

    private var isChosen: Bool { chosen == style }

    private var picture: some View {
        ZStack(alignment: style == .system ? .topTrailing : .trailing) {
            // A desktop inside the black border that the swell is part of.
            RoundedRectangle(cornerRadius: 11, style: .continuous).fill(.black)
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(LinearGradient(colors: [Color(white: 0.62), Color(white: 0.36)], startPoint: .topLeading, endPoint: .bottomTrailing))
                .padding(5)
            switch style {
            case .system:
                HStack(spacing: 5) {
                    Image(systemName: "speaker.wave.2.fill").font(.system(size: 8))
                    level(width: 34, height: 3, filled: 22, upright: false)
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 7).frame(height: 18)
                .background(.black.opacity(0.35), in: Capsule())
                .padding(.trailing, 12).padding(.top, 12)
            case .edge:
                SwellShape().fill(.black).frame(width: 25, height: 88)
                VStack(spacing: 5) {
                    level(width: 4, height: 44, filled: 30, upright: true)
                    Image(systemName: "speaker.wave.2.fill").font(.system(size: 8)).foregroundStyle(.white)
                }
                .padding(.trailing, 8)
            }
        }
        .frame(height: 118)
        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
    }

    private func level(width: CGFloat, height: CGFloat, filled: CGFloat, upright: Bool) -> some View {
        Capsule().fill(.white.opacity(0.3)).frame(width: width, height: height)
            .overlay(alignment: upright ? .bottom : .leading) {
                Capsule().fill(.white).frame(width: upright ? width : filled, height: upright ? filled : height)
            }
    }
}

/// The real swell's outline, scaled down.
private struct SwellShape: Shape {
    func path(in rect: CGRect) -> Path {
        // Drawn at twice the size, so its curves keep their proportions.
        let large = CGRect(x: 0, y: 0, width: rect.width * 2, height: rect.height * 2)
        let size = Swell.Size(length: large.height - 2 * Swell.ear, depth: large.width)
        return Path(Swell.path(size, at: .right, in: large)).applying(CGAffineTransform(scaleX: 0.5, y: 0.5))
    }
}
