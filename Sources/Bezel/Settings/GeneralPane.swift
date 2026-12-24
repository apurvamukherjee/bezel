import AppKit
import ApplicationServices
import BezelCore
import ServiceManagement
import SwiftUI
import UniformTypeIdentifiers

private typealias Key = Settings.Key

struct GeneralPane: View {
    @AppStorage(Key.enabled.rawValue) private var enabled = true
    @AppStorage(Key.magicMouse.rawValue) private var magicMouse = false
    @State private var trusted = AXIsProcessTrusted()
    @State private var openAtLogin = SMAppService.mainApp.status == .enabled
    @State private var confirmsReset = false
    @State private var problem: String?

    var body: some View {
        Form {
            Section {
                Toggle(isOn: $enabled) {
                    Text("Edges and corners")
                    Text("Bezel costs nothing while your fingers are away from the edges.")
                }
                Toggle(isOn: $magicMouse) {
                    Text("Magic Mouse")
                    Text("Slide along its left or right side for the same jobs as those edges.")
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
            Section("Your settings") {
                LabeledContent {
                    Button("Export…", action: export)
                    Button("Import…", action: load)
                } label: {
                    Text("Settings file")
                    Text("Keep a copy, or carry your setup to another Mac.")
                }
                LabeledContent("Start over") {
                    Button("Reset All Settings…", role: .destructive) { confirmsReset = true }
                }
            }
        }
        .onAccessibilityChange { trusted = $0 }
        .confirmationDialog("Reset every edge, corner and app rule?", isPresented: $confirmsReset) {
            Button("Reset All Settings", role: .destructive) { PlanStore.shared.replace(with: Settings()) }
        } message: {
            Text("Export your settings first if you might want them back.")
        }
        .alert("The settings weren't imported", isPresented: Binding { problem != nil } set: { if !$0 { problem = nil } }) {
            Button("OK") { problem = nil }
        } message: {
            Text(problem ?? "")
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

    private func export() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "bezel settings.json"
        panel.allowedContentTypes = [.json]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try SettingsFile.data(for: PlanStore.shared.settings).write(to: url)
        } catch {
            NSAlert(error: error).runModal()
        }
    }

    private func load() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            PlanStore.shared.replace(with: try SettingsFile.settings(from: Data(contentsOf: url)))
        } catch SettingsFile.Failure.notSettings {
            problem = "“\(url.lastPathComponent)” isn't a bezel settings file. Nothing has changed."
        } catch SettingsFile.Failure.tooNew {
            problem = "“\(url.lastPathComponent)” was saved by a newer bezel. Update this one, then import it again."
        } catch {
            problem = error.localizedDescription
        }
    }
}
