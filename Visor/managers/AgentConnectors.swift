import Defaults
import Foundation

struct ConnectorError: LocalizedError {
    let errorDescription: String?
    init(_ message: String) { errorDescription = message }
}

/// Puts the `visor` tool on the PATH and wires coding agents to it. Every
/// change to someone's config is additive, backed up first, and undoable.
@MainActor
enum AgentConnectors {
    // MARK: - Command-line tool

    static var helperURL: URL {
        Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/visor")
    }

    /// Where `visor` goes: /usr/local/bin when it's writable (on every PATH),
    /// else ~/.local/bin.
    static var linkURL: URL {
        let shared = URL(fileURLWithPath: "/usr/local/bin")
        if FileManager.default.isWritableFile(atPath: shared.path) { return shared.appendingPathComponent("visor") }
        return FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".local/bin/visor")
    }

    /// The installed link, if one points at this Visor.
    static var installedLink: URL? {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let candidates = [URL(fileURLWithPath: "/usr/local/bin/visor"), home.appendingPathComponent(".local/bin/visor")]
        return candidates.first { link in
            (try? FileManager.default.destinationOfSymbolicLink(atPath: link.path)) == helperURL.path
        }
    }

    static var isOnPath: Bool {
        guard let link = installedLink else { return false }
        return pathFinds(link, in: zshrcText)
    }

    /// Whether a new shell finds `link`: a GUI app's PATH is launchd's, not the
    /// shell's, so ~/.zshrc (the given text of it) has to say so too.
    private static func pathFinds(_ link: URL, in startup: String) -> Bool {
        let folder = link.deletingLastPathComponent().path
        let launchd = (ProcessInfo.processInfo.environment["PATH"] ?? "").split(separator: ":").contains { $0 == folder }
        guard folder != "/usr/local/bin", !launchd else { return true }
        guard usesZsh else { return false }
        return [folder, "$HOME/.local/bin", "${HOME}/.local/bin", "~/.local/bin"].contains { startup.contains($0) }
    }

    @discardableResult
    static func installTool() throws -> URL {
        if let installedLink { return installedLink }
        guard FileManager.default.isExecutableFile(atPath: helperURL.path) else {
            throw ConnectorError("This build of Visor doesn't include the visor tool.")
        }
        let link = linkURL
        let manager = FileManager.default
        try manager.createDirectory(at: link.deletingLastPathComponent(), withIntermediateDirectories: true)
        if (try? manager.destinationOfSymbolicLink(atPath: link.path)) != nil {
            try manager.removeItem(at: link)
        } else if manager.fileExists(atPath: link.path) {
            throw ConnectorError("\(link.path) already exists and isn't Visor's. Move it, then try again.")
        }
        try manager.createSymbolicLink(at: link, withDestinationURL: helperURL)
        try writeShellBlock(link: link, hook: isShellHookOn)
        Defaults[.devTab] = true
        return link
    }

    static func uninstallTool() throws {
        guard let installedLink else { return }
        try FileManager.default.removeItem(at: installedLink)
        try writeShellBlock(link: nil, hook: false)
    }

    // MARK: - Shell (~/.zshrc)

    /// The block is written only for zsh, the shell macOS sets up by default; other shells get the snippet to paste.
    static let usesZsh: Bool = {
        guard let entry = getpwuid(getuid()), let shell = entry.pointee.pw_shell else { return false }
        return String(cString: shell).hasSuffix("/zsh")
    }()

    static var zshrc: URL {
        // Dotfile managers keep ~/.zshrc as a link; write through it rather than over it.
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".zshrc").resolvingSymlinksInPath()
    }

    private static var zshrcText: String {
        (try? String(contentsOf: zshrc, encoding: .utf8)) ?? ""
    }

    static var isShellHookOn: Bool {
        ShellBlock.lines(in: zshrcText).contains { $0.contains("shell-init") }
    }

    /// For a tool installed before Visor wrote ~/.zshrc itself.
    static func addToPath() throws {
        try writeShellBlock(link: installedLink, hook: isShellHookOn)
    }

    /// Long-running commands in any zsh report to the notch on their own (see `visor shell-init`).
    static func setShellHook(_ enabled: Bool) throws {
        try writeShellBlock(link: enabled ? installTool() : installedLink, hook: enabled)
    }

    /// Rewrites Visor's block in ~/.zshrc: the PATH line when nothing else in the
    /// file already puts the tool's folder on it, and the hook when it's on.
    private static func writeShellBlock(link: URL?, hook: Bool) throws {
        guard usesZsh else { return }
        let text = zshrcText
        var lines: [String] = []
        if let link {
            if !pathFinds(link, in: ShellBlock.outside(text)) {
                lines.append("export PATH=\"\(link.deletingLastPathComponent().path):$PATH\"")
            }
            if hook {
                let tool = shellQuoted(link.path)
                lines.append("[[ -x \(tool) ]] && eval \"$(\(tool) shell-init zsh)\"")
            }
        }
        let updated = ShellBlock.replacing(in: text, with: lines)
        guard updated != text else { return }
        try backup(zshrc)
        try updated.write(to: zshrc, atomically: true, encoding: .utf8)
    }

    // MARK: - Claude Code

    static var claudeSettings: URL {
        // Through a dotfiles link, like ~/.zshrc: an atomic write would replace the link with a plain file.
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".claude/settings.json").resolvingSymlinksInPath()
    }

    /// Which hook says what to the notch (see `visor agent claude`).
    static let claudeEvents = ["UserPromptSubmit", "PostToolUse", "Notification", "Stop", "SessionEnd"]
    private static let marker = "agent claude"

    static var isClaudeConnected: Bool {
        guard let hooks = (try? readJSON(claudeSettings))?["hooks"] as? [String: Any] else { return false }
        return claudeEvents.allSatisfy { contains(hooks[$0]) }
    }

    /// Adds one hook per event, beside whatever hooks are already there.
    static func connectClaude() throws {
        let tool = try installTool()
        var settings = try readJSON(claudeSettings) ?? [:]
        var hooks = settings["hooks"] as? [String: Any] ?? [:]
        let command = "\(shellQuoted(tool.path)) agent claude"
        for event in claudeEvents where !contains(hooks[event]) {
            var groups = hooks[event] as? [[String: Any]] ?? []
            groups.append(["hooks": [["type": "command", "command": command, "timeout": 5]]])
            hooks[event] = groups
        }
        settings["hooks"] = hooks
        try writeJSON(settings, to: claudeSettings)
        Defaults[.devTab] = true
    }

    static func disconnectClaude() throws {
        try removeHooks(for: claudeEvents + [cockpitEvent])
        Defaults[.agentCockpit] = false
    }

    // MARK: - Agent cockpit

    /// Claude Code asks this hook before it shows a permission prompt; the
    /// notch answers it, or hands it back (see `visor agent claude`).
    static let cockpitEvent = "PermissionRequest"

    static var isCockpitConnected: Bool {
        guard let hooks = (try? readJSON(claudeSettings))?["hooks"] as? [String: Any] else { return false }
        return contains(hooks[cockpitEvent])
    }

    /// Adds the PermissionRequest hook, with a timeout past the longest the notch waits.
    static func connectCockpit() throws {
        let tool = try installTool()
        var settings = try readJSON(claudeSettings) ?? [:]
        var hooks = settings["hooks"] as? [String: Any] ?? [:]
        if !contains(hooks[cockpitEvent]) {
            var groups = hooks[cockpitEvent] as? [[String: Any]] ?? []
            let command = "\(shellQuoted(tool.path)) agent claude"
            groups.append(["hooks": [["type": "command", "command": command, "timeout": Cockpit.hookTimeout]]])
            hooks[cockpitEvent] = groups
            settings["hooks"] = hooks
            try writeJSON(settings, to: claudeSettings)
        }
        Defaults[.agentCockpit] = true
        Defaults[.devTab] = true
    }

    static func disconnectCockpit() throws {
        try removeHooks(for: [cockpitEvent])
        Defaults[.agentCockpit] = false
    }

    /// Takes out Visor's hooks for these events and leaves everyone else's.
    private static func removeHooks(for events: [String]) throws {
        guard var settings = try readJSON(claudeSettings), var hooks = settings["hooks"] as? [String: Any] else { return }
        for event in events {
            guard let groups = hooks[event] as? [[String: Any]] else { continue }
            let kept = groups.compactMap { group -> [String: Any]? in
                var group = group
                let commands = (group["hooks"] as? [[String: Any]] ?? []).filter { !(($0["command"] as? String) ?? "").contains(marker) }
                if commands.isEmpty { return nil }
                group["hooks"] = commands
                return group
            }
            hooks[event] = kept.isEmpty ? nil : kept
        }
        settings["hooks"] = hooks.isEmpty ? nil : hooks
        try writeJSON(settings, to: claudeSettings)
    }

    private static func contains(_ event: Any?) -> Bool {
        (event as? [[String: Any]] ?? []).contains { group in
            (group["hooks"] as? [[String: Any]] ?? []).contains { (($0["command"] as? String) ?? "").contains(marker) }
        }
    }

    // MARK: - Codex

    static var codexConfig: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".codex/config.toml").resolvingSymlinksInPath()
    }

    static func codexLine(tool: URL) -> String {
        "notify = [\"\(tool.path)\", \"agent\", \"codex\"]"
    }

    static var isCodexConnected: Bool {
        guard let text = try? String(contentsOf: codexConfig, encoding: .utf8) else { return false }
        return text.contains("\"agent\", \"codex\"")
    }

    enum CodexResult { case connected, needsManualEdit(line: String) }

    /// Codex takes one `notify` program. When there's already one, it's theirs:
    /// hand back the line to paste rather than replace it.
    static func connectCodex() throws -> CodexResult {
        let tool = try installTool()
        let line = codexLine(tool: tool)
        let text = (try? String(contentsOf: codexConfig, encoding: .utf8)) ?? ""
        if text.contains("\"agent\", \"codex\"") { return .connected }
        if text.split(separator: "\n").contains(where: { $0.trimmingCharacters(in: .whitespaces).hasPrefix("notify") }) {
            return .needsManualEdit(line: line)
        }
        try backup(codexConfig)
        // A top-level key must come before the first [table], so it goes first.
        try FileManager.default.createDirectory(at: codexConfig.deletingLastPathComponent(), withIntermediateDirectories: true)
        try (line + "\n" + text).write(to: codexConfig, atomically: true, encoding: .utf8)
        Defaults[.devTab] = true
        return .connected
    }

    static func disconnectCodex() throws {
        guard let text = try? String(contentsOf: codexConfig, encoding: .utf8) else { return }
        let kept = text.split(separator: "\n", omittingEmptySubsequences: false).filter { !$0.contains("\"agent\", \"codex\"") }
        try kept.joined(separator: "\n").write(to: codexConfig, atomically: true, encoding: .utf8)
    }

    // MARK: - Files

    private static func readJSON(_ url: URL) throws -> [String: Any]? {
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        let data = try Data(contentsOf: url)
        if data.isEmpty { return [:] }
        guard let object = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw ConnectorError("\(url.path) isn't a JSON object, so it was left alone.")
        }
        return object
    }

    private static func writeJSON(_ object: [String: Any], to url: URL) throws {
        try backup(url)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let data = try JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .withoutEscapingSlashes])
        try data.write(to: url, options: .atomic)
    }

    /// The file as it was before Visor first touched it, beside it.
    private static func backup(_ url: URL) throws {
        let copy = url.appendingPathExtension("visor-backup")
        let manager = FileManager.default
        guard manager.fileExists(atPath: url.path), !manager.fileExists(atPath: copy.path) else { return }
        try manager.copyItem(at: url, to: copy)
    }

    private static func shellQuoted(_ path: String) -> String {
        path.contains(" ") ? "'\(path.replacingOccurrences(of: "'", with: "'\\''"))'" : path
    }
}
