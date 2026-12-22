import Defaults
import SwiftUI

struct About: View {
    @ObservedObject private var updates = UpdateChecker.shared
    @State private var iconHovered = false
    @State private var iconTaps = 0

    private static let repo = "https://github.com/apurvamukherjee/visor-macos"
    private struct Destination {
        let title: LocalizedStringKey
        let symbol: String
        let url: String
    }

    private static let links = [
        Destination(title: "GitHub", symbol: "chevron.left.forwardslash.chevron.right", url: repo),
        Destination(title: "What's New", symbol: "sparkles", url: repo + "/blob/main/CHANGELOG.md"),
        Destination(title: "Report a Bug", symbol: "ladybug", url: repo + "/issues/new"),
        Destination(title: "Website", symbol: "globe", url: "https://apurvamukherjee.github.io/visor-macos/"),
    ]

    var body: some View {
        VStack(spacing: 0) {
            hero
            Form {
                if !WhatsNew.notes.isEmpty {
                    Section {
                        ForEach(WhatsNew.notes, id: \.self) { note in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(note.headline).fontWeight(.semibold)
                                Text((try? AttributedString(markdown: note.detail)) ?? AttributedString(note.detail)).foregroundStyle(.secondary)
                            }
                        }
                    } header: {
                        Text("New in \(WhatsNew.version)")
                    }
                    .id("whatsNew")
                }

                Section {
                    Defaults.Toggle(key: .checkForUpdates) {
                        Text("Check for updates automatically")
                    }
                    .onChange { enabled in
                        if enabled {
                            UpdateChecker.shared.startAutomaticChecks()
                        } else {
                            UpdateChecker.shared.stopAutomaticChecks()
                        }
                    }
                    .settingAnchor("checkForUpdates")
                    HStack {
                        if let release = updates.available {
                            Text("Visor \(release.version) is available.")
                            Spacer()
                            Button("Download") { NSWorkspace.shared.open(release.url) }
                        } else {
                            Text(updates.lastError.map { "Couldn't check: \($0)" } ?? "Asks GitHub once a day.")
                                .foregroundStyle(.secondary)
                            Spacer()
                            Button("Check Now") { Task { await updates.check() } }
                                .disabled(updates.isChecking)
                        }
                    }
                } header: {
                    Text("Updates")
                }
            }
        }
        .navigationTitle("About")
    }

    private var build: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "" }

    private var hero: some View {
        VStack(spacing: 8) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 92, height: 92)
                .shadow(color: .black.opacity(0.18), radius: 10, y: 5)
                .scaleEffect(iconHovered ? 1.07 : 1)
                .rotationEffect(.degrees(iconHovered ? -5 : 0))
                .animation(.spring(response: 0.35, dampingFraction: 0.5), value: iconHovered)
                .onHover { iconHovered = $0 }
                .onTapGesture(perform: tapIcon)
                .help("Say hello")
            Text(verbatim: "Visor").font(.system(size: 28, weight: .bold, design: .rounded))
            Text("Your notch, finally doing something.")
                .foregroundStyle(.secondary)
            Text(verbatim: "Version \(WhatsNew.version) (\(build))")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(.quaternary, in: .capsule)
                .textSelection(.enabled)
            HStack(spacing: 4) {
                Text("Made with 🫶🏻 by")
                Link("Apurva", destination: URL(string: "https://apurva.space")!)
            }
            .font(.callout)
            HStack(spacing: 8) {
                ForEach(Self.links, id: \.url) { link in
                    Button {
                        if let url = URL(string: link.url) { NSWorkspace.shared.open(url) }
                    } label: {
                        Label(link.title, systemImage: link.symbol)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 22)
        .padding(.bottom, 6)
    }

    /// Every fifth click, the real notch says hello again.
    private func tapIcon() {
        iconTaps += 1
        guard iconTaps.isMultiple(of: 5) else { return }
        NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now)
        VisorViewCoordinator.shared.helloAnimationRunning = true
        CommandCenter.shared.openNotch?()
    }
}
