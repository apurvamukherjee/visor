import Defaults
import SwiftUI

/// Settings › Developer: the `visor` tool, agent connectors and the Dev tab.
struct DeveloperSettings: View {
    @Default(.devTab) private var devTab
    @Default(.cockpitWait) private var cockpitWait
    @State private var toolLink = AgentConnectors.installedLink
    @State private var claude = AgentConnectors.isClaudeConnected
    @State private var cockpit = AgentConnectors.isCockpitConnected
    @State private var codex = AgentConnectors.isCodexConnected
    @State private var shellHook = AgentConnectors.isShellHookOn
    @State private var shellChanged = false
    @State private var codexLine: String?
    @State private var error: String?

    var body: some View {
        Form {
            Section {
                Defaults.Toggle(key: .devTab) {
                    Text("Dev tab in the notch")
                    Text("Builds, coding agents and the servers running on localhost, beside Home and Shelf.")
                }
                .settingAnchor("devTab")
            }

            Section {
                LabeledContent {
                    if toolLink != nil {
                        Button("Remove") { act { try AgentConnectors.uninstallTool() } }
                    } else {
                        Button("Install") { act { try AgentConnectors.installTool() } }
                    }
                } label: {
                    Text("visor command")
                    Text(toolLink.map { "Installed at \($0.path)" } ?? "Lets scripts and agents talk to the notch.")
                }
                if let toolLink, !AgentConnectors.isOnPath {
                    if AgentConnectors.usesZsh {
                        LabeledContent {
                            Button("Add to ~/.zshrc") { act { try AgentConnectors.addToPath() } }
                        } label: {
                            Text("Your shell can't find it yet")
                        }
                    } else {
                        snippet("export PATH=\"\(toolLink.deletingLastPathComponent().path):$PATH\"",
                                caption: "Add this to your shell's startup file so it finds visor:")
                    }
                }
                if AgentConnectors.usesZsh {
                    Toggle(isOn: Binding(get: { shellHook }, set: { enabled in act { try AgentConnectors.setShellHook(enabled) } })) {
                        Text("Show long-running commands in the notch")
                        Text("Any command in the terminal that runs past 10 seconds shows here, then how it ended. Adds a line to ~/.zshrc.")
                    }
                    .settingAnchor("shellHook")
                }
                if shellChanged {
                    Label("Open a new terminal tab for this to take effect.", systemImage: "info.circle")
                        .foregroundStyle(.secondary)
                }
                snippet("visor run -- npm test", caption: "Show any command's progress, however short, and how it ended:")
            } header: {
                Text("Command line")
            } footer: {
                Text("Also: visor notify, visor progress, visor timer, visor task. Run visor help for the rest.")
            }

            Section {
                connector("Claude Code", connected: claude,
                          detail: "Shows when Claude is working, needs your permission, or is done. Adds hooks to ~/.claude/settings.json and keeps a backup.",
                          connect: { try AgentConnectors.connectClaude() },
                          disconnect: { try AgentConnectors.disconnectClaude() })
                Toggle(isOn: Binding(get: { cockpit }, set: { enabled in
                    act { try enabled ? AgentConnectors.connectCockpit() : AgentConnectors.disconnectCockpit() }
                })) {
                    Text("Answer Claude Code's permission prompts in the notch")
                    Text("""
                    Shows the tool and what it will run, with Allow and Deny. With the pointer on the card, ⌘↩ allows and ⎋ denies. \
                    Risky commands such as rm, sudo or a forced push need a press and hold. \
                    Adds a PermissionRequest hook to ~/.claude/settings.json.
                    """)
                }
                .settingAnchor("agentCockpit")
                if cockpit {
                    Picker(selection: $cockpitWait) {
                        ForEach(Cockpit.waitChoices, id: \.self) { seconds in
                            Text(Self.waitLabel(seconds)).tag(seconds)
                        }
                    } label: {
                        Text("Hand back to the terminal after")
                        Text("If you don't answer in the notch by then, Claude Code asks in the terminal as usual.")
                    }
                    .settingAnchor("cockpitWait")
                }
                connector("Codex", connected: codex,
                          detail: "Shows when a Codex turn finishes. Adds a notify line to ~/.codex/config.toml.",
                          connect: {
                              if case let .needsManualEdit(line) = try AgentConnectors.connectCodex() { codexLine = line }
                          },
                          disconnect: { try AgentConnectors.disconnectCodex() })
                if let codexLine {
                    snippet(codexLine, caption: "Codex already runs a notify program. To use Visor instead, replace that line with:")
                }
                snippet("visor agent generic working --id my-agent", caption: "Any other agent: send working, waiting, done or end.")
            } header: {
                Text("Coding agents")
            }

            if let error {
                Section {
                    Label(error, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                }
            }
        }
    }

    private func connector(_ name: String, connected: Bool, detail: String,
                           connect: @escaping () throws -> Void, disconnect: @escaping () throws -> Void) -> some View {
        LabeledContent {
            Button(connected ? "Disconnect" : "Connect") { act(connected ? disconnect : connect) }
        } label: {
            HStack(spacing: 6) {
                Text(name)
                if connected {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                        .accessibilityLabel("Connected")
                }
            }
            Text(detail)
        }
    }

    private func snippet(_ code: String, caption: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(caption).font(.callout).foregroundStyle(.secondary)
            HStack {
                Text(code)
                    .font(.system(.callout, design: .monospaced))
                    .textSelection(.enabled)
                    .lineLimit(2)
                Spacer()
                Button {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(code, forType: .string)
                } label: {
                    Image(systemName: "doc.on.doc")
                }
                .buttonStyle(.borderless)
                .help("Copy")
                .accessibilityLabel("Copy")
            }
            .padding(8)
            .background(RoundedRectangle(cornerRadius: 6).fill(.quaternary.opacity(0.6)))
        }
    }

    private func act(_ change: () throws -> Void) {
        let before = try? Data(contentsOf: AgentConnectors.zshrc)
        do {
            try change()
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
        shellChanged = shellChanged || before != (try? Data(contentsOf: AgentConnectors.zshrc))
        shellHook = AgentConnectors.isShellHookOn
        toolLink = AgentConnectors.installedLink
        claude = AgentConnectors.isClaudeConnected
        cockpit = AgentConnectors.isCockpitConnected
        codex = AgentConnectors.isCodexConnected
    }

    private static func waitLabel(_ seconds: Int) -> String {
        seconds < 60 ? "\(seconds) seconds" : seconds == 60 ? "1 minute" : "\(seconds / 60) minutes"
    }
}
