import SwiftUI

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
            Text("The edges of your trackpad, turned into controls.\nNo polling, no network, nothing running between touches.")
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
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
