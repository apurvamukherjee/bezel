import BezelCore
import SwiftUI

/// Title-bar swipes, with a picture of each one.
struct WindowsPane: View {
    @AppStorage(Settings.Key.windowGestures.rawValue) private var windowGestures = false

    /// macOS 15's own edge tiling, which fights snapping for the same window.
    private static var systemTilingOn: Bool {
        UserDefaults(suiteName: "com.apple.WindowManager")?.object(forKey: "EnableTilingByEdgeDrag") as? Bool ?? false
    }

    var body: some View {
        Form {
            Section {
                Toggle(isOn: $windowGestures) {
                    Text("Snap windows with a swipe")
                    Text("Put the pointer on a window's title bar and swipe two fingers. "
                        + "A preview shows where it will land; lift to let go.")
                }
                Grid(horizontalSpacing: 14, verticalSpacing: 14) {
                    GridRow {
                        SwipeTile("Left half", "arrow.left", .left)
                        SwipeTile("Fill the screen", "arrow.up", .fill)
                        SwipeTile("Right half", "arrow.right", .right)
                    }
                    GridRow {
                        SwipeTile("Any quarter", "arrow.up.right", .topRight)
                        SwipeTile("Back where it was", "arrow.down", .restore)
                        SwipeTile("Next display", "arrow.right.to.line", .throwRight)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .opacity(windowGestures ? 1 : 0.45)
                .animation(.easeOut(duration: 0.2), value: windowGestures)
            } footer: {
                Text("The same swipe again changes the size: a half becomes ⅔, then ⅓. A corner can move the window in front, too.")
                    .foregroundStyle(.secondary)
            }
            if windowGestures, Self.systemTilingOn {
                Section {
                    LabeledContent {
                        Button("Desktop & Dock…") {
                            if let url = URL(string: "x-apple.systempreferences:com.apple.Desktop-Settings.extension") {
                                NSWorkspace.shared.open(url)
                            }
                        }
                    } label: {
                        Label("macOS tiles windows dragged to an edge, too", systemImage: "exclamationmark.triangle")
                        Text("Both can move the same window. Turn off “Drag windows to screen edges to tile” "
                            + "to leave snapping to bezel.")
                    }
                }
            }
        }
    }
}

/// A small screen with the window where the swipe puts it, and the way the fingers go.
private struct SwipeTile: View {
    let name: String
    let arrow: String
    let target: SnapTarget

    init(_ name: String, _ arrow: String, _ target: SnapTarget) {
        self.name = name
        self.arrow = arrow
        self.target = target
    }

    var body: some View {
        VStack(spacing: 7) {
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Color(white: 0.16))
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(.white.opacity(0.9))
                    .frame(width: window.width, height: window.height)
                    .offset(x: window.minX, y: window.minY)
                    .shadow(color: .white.opacity(0.35), radius: 5)
                Image(systemName: arrow)
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(target == .throwRight ? .white : Color(white: 0.16))
                    .frame(width: arrowArea.width, height: arrowArea.height)
                    .offset(x: arrowArea.minX, y: arrowArea.minY)
            }
            .frame(width: Self.screen.width, height: Self.screen.height)
            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(.white.opacity(0.14)))
            Text(name).font(.callout)
        }
        .accessibilityElement(children: .combine)
    }

    private static let screen = CGSize(width: 132, height: 82)

    private var window: CGRect {
        let visible = CGRect(origin: .zero, size: Self.screen).insetBy(dx: 5, dy: 5)
        return switch target {
        case .restore: CGRect(x: 38, y: 20, width: 56, height: 42)
        // Half gone, on its way to the display beside this one.
        case .throwRight: CGRect(x: 104, y: 16, width: 56, height: 50)
        default: (SnapLayout.frame(for: target, in: visible) ?? visible).insetBy(dx: 1.5, dy: 1.5)
        }
    }

    private var arrowArea: CGRect { target == .throwRight ? CGRect(x: 0, y: 0, width: 104, height: Self.screen.height) : window }
}
