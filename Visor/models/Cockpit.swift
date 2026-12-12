import Foundation

// Foundation only, so scripts/check-cockpit.swift can compile it alone. The
// app and the `visor` tool both build it: one side asks, the other answers.

/// The agent cockpit: Claude Code's permission prompts, answered in the notch.
///
/// Claude Code runs `visor agent claude` as a PermissionRequest hook. The tool
/// sends the request over a Unix socket that only this user can open, then
/// waits for Allow, Deny or "leave it to the terminal". No answer in time, or
/// no Visor listening, means no output, so Claude Code shows its own prompt.
enum Cockpit {
    /// ~/Library/Application Support/Visor/Cockpit/cockpit.sock. The folder is 0700.
    static func socketPath(home: URL = FileManager.default.homeDirectoryForCurrentUser) -> String {
        home.appendingPathComponent("Library/Application Support/Visor/Cockpit/cockpit.sock").path
    }

    /// The longest Visor holds a prompt before handing it back to the terminal.
    static let maxWait: TimeInterval = 300
    /// The hook's own timeout in settings.json, past `maxWait` so Visor always answers first.
    static let hookTimeout = 330
    /// A request line bigger than this is dropped (a whole file being written, say).
    static let maxLine = 256 * 1024

    static let waitChoices: [Int] = [30, 60, 120, 300]

    struct Request: Codable, Equatable {
        /// Claude Code's session id, which keys the agent's activity too.
        var session: String
        var source: String
        var project: String
        /// The terminal or editor it runs in.
        var app: String?
        var tool: String
        /// What it will do, in a line or two: the command, the file, the address.
        var summary: String
        /// What else helps decide: Claude's description of a command, an edit's new text.
        var detail: String?
    }

    enum Decision: String, Codable {
        case allow, deny
        /// Leave it to Claude Code's own prompt in the terminal.
        case pass
    }

    struct Answer: Codable, Equatable {
        var decision: Decision
    }

    /// AskUserQuestion wants answers, not a yes, so it stays in the terminal.
    static func handles(tool: String) -> Bool {
        tool != "AskUserQuestion"
    }

    static let denyMessage = "The user denied this from the Visor notch."

    /// What the hook prints for Claude Code; nil prints nothing (Claude asks as usual).
    static func hookOutput(_ decision: Decision, tool: String, input: [String: Any]) -> Data? {
        var verdict: [String: Any]
        switch decision {
        case .pass:
            return nil
        case .allow:
            verdict = ["behavior": "allow"]
            // ExitPlanMode only takes an allow that carries its input.
            if tool == "ExitPlanMode" { verdict["updatedInput"] = input }
        case .deny:
            verdict = ["behavior": "deny", "message": denyMessage]
        }
        let output: [String: Any] = ["hookSpecificOutput": ["hookEventName": "PermissionRequest", "decision": verdict]]
        return try? JSONSerialization.data(withJSONObject: output, options: [.sortedKeys, .withoutEscapingSlashes])
    }
}

// MARK: - What a tool call does, in a line

enum ToolSummary {
    static let summaryLimit = 1200
    static let detailLimit = 600

    /// The line the card shows in monospace, and the quieter line under it.
    static func describe(tool: String, input: [String: Any]) -> (summary: String, detail: String?) { // swiftlint:disable:this cyclomatic_complexity
        func string(_ key: String) -> String? {
            guard let value = input[key] as? String else { return nil }
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }
        let summary: String
        var detail: String?
        switch tool {
        case "Bash", "PowerShell", "Monitor":
            summary = string("command") ?? ""
            detail = string("description")
        case "Edit":
            summary = string("file_path") ?? ""
            detail = string("new_string")
        case "MultiEdit":
            summary = string("file_path") ?? ""
            let count = (input["edits"] as? [Any])?.count ?? 0
            detail = count == 1 ? "1 edit" : "\(count) edits"
        case "Write":
            summary = string("file_path") ?? ""
            detail = string("content")
        case "NotebookEdit":
            summary = string("notebook_path") ?? ""
            detail = string("new_source")
        case "Read":
            summary = string("file_path") ?? ""
        case "WebFetch":
            summary = string("url") ?? ""
            detail = string("prompt")
        case "WebSearch":
            summary = string("query") ?? ""
        case "Grep":
            summary = [string("pattern"), string("path")].compactMap { $0 }.joined(separator: "  in ")
        case "Glob":
            summary = [string("pattern"), string("path")].compactMap { $0 }.joined(separator: "  in ")
        case "Task", "Agent":
            summary = string("description") ?? "Start a subagent"
            detail = string("prompt")
        case "ExitPlanMode":
            summary = "Leave plan mode and start working"
            detail = string("plan")
        default:
            summary = compactJSON(input)
        }
        return (clip(summary.isEmpty ? compactJSON(input) : summary, summaryLimit), detail.map { clip($0, detailLimit) })
    }

    /// One line for the trail: "npm test", "ContentView.swift".
    static func trailLine(tool: String, input: [String: Any]) -> String {
        var line = describe(tool: tool, input: input).summary
        if ["Edit", "MultiEdit", "Write", "Read", "NotebookEdit"].contains(tool) {
            line = URL(fileURLWithPath: line).lastPathComponent
        }
        let first = line.split(separator: "\n", omittingEmptySubsequences: true).first.map(String.init) ?? line
        return clip(first, 80)
    }

    /// The SF Symbol a tool ticks past as in the closed notch.
    static func symbol(for tool: String) -> String {
        if tool.hasPrefix("mcp__") { return "puzzlepiece.extension" }
        return switch tool {
        case "Bash", "PowerShell", "Monitor", "BashOutput", "KillShell": "terminal"
        case "Read": "doc.text"
        case "Edit", "MultiEdit", "Write", "NotebookEdit": "pencil"
        case "Grep", "Glob", "LS": "magnifyingglass"
        case "WebFetch", "WebSearch": "globe"
        case "Task", "Agent": "person.2"
        case "TodoWrite", "TaskCreate", "TaskUpdate": "checklist"
        case "ExitPlanMode": "list.bullet.clipboard"
        case "Skill": "wand.and.stars"
        default: "wrench.and.screwdriver"
        }
    }

    static func compactJSON(_ input: [String: Any]) -> String {
        guard !input.isEmpty, JSONSerialization.isValidJSONObject(input),
              let data = try? JSONSerialization.data(withJSONObject: input, options: [.sortedKeys, .withoutEscapingSlashes]),
              let text = String(data: data, encoding: .utf8) else { return "" }
        return text
    }

    static func clip(_ text: String, _ limit: Int) -> String {
        text.count > limit ? String(text.prefix(limit - 1)) + "…" : text
    }
}

// MARK: - Commands that need a press and hold

/// Shell commands that are hard to take back: these get a red rim, and Allow
/// needs a press and hold instead of a click or ⌘↩. A best guess from the
/// words, not a parser: anything it misses still asks, it just asks gently.
enum CommandRisk {
    /// Why a command is risky, for the card, or nil.
    static func reason(tool: String, summary: String) -> String? {
        guard ["Bash", "PowerShell"].contains(tool) else { return nil }
        return reason(command: summary)
    }

    // swiftlint:disable:next cyclomatic_complexity
    static func reason(command: String) -> String? {
        let lowered = command.lowercased()
        if lowered.range(of: #"\b(curl|wget)\b[^|]*\|\s*(sudo\s+)?(ba|z|da)?sh\b"#, options: .regularExpression) != nil {
            return "Runs a script from the internet"
        }
        for words in simpleCommands(command) {
            guard let name = words.first.map(basename) else { continue }
            let args = Array(words.dropFirst())
            let recursive = args.contains { $0 == "-R" || $0.hasPrefix("--recursive") }
            let forceKill = args.contains("-9") || args.contains("-KILL") || args.contains("-SIGKILL")
            switch name {
            case "sudo", "doas":
                return "Runs as root"
            case "rm", "rmdir", "shred", "srm", "unlink":
                return "Deletes files"
            case "dd":
                return "Writes raw disk data"
            case "diskutil":
                if args.contains(where: { $0.lowercased().hasPrefix("erase") || $0 == "partitionDisk" }) { return "Erases a disk" }
            case "chmod", "chown":
                if recursive { return "Changes a whole folder's permissions" }
            case "find":
                if args.contains("-delete") || (args.contains("-exec") && args.contains("rm")) { return "Deletes files" }
            case "git":
                if let reason = gitReason(args) { return reason }
            case "kill", "killall", "pkill":
                if forceKill { return "Force-quits processes" }
            default:
                if name.hasPrefix("mkfs") || name.hasPrefix("newfs") { return "Formats a disk" }
            }
        }
        return nil
    }

    private static func gitReason(_ args: [String]) -> String? {
        // Skip options that come before the subcommand, like -C path.
        var rest = args[...]
        while let first = rest.first, first.hasPrefix("-") {
            rest = rest.dropFirst(first == "-C" || first == "-c" ? 2 : 1)
        }
        guard let sub = rest.first else { return nil }
        let options = Array(rest.dropFirst())
        switch sub {
        case "push":
            let force = options.contains { $0 == "-f" || $0.hasPrefix("--force") || $0 == "--mirror" || $0 == "--delete" || $0 == "-d" }
                || options.contains { $0.hasPrefix("+") || $0.hasPrefix(":") }
                || options.contains { $0.hasPrefix("-") && !$0.hasPrefix("--") && $0.contains("f") }
            return force ? "Force-pushes" : nil
        case "reset":
            return options.contains("--hard") ? "Throws away uncommitted work" : nil
        case "clean":
            let force = options.contains { ($0.hasPrefix("-") && !$0.hasPrefix("--") && $0.contains("f")) || $0 == "--force" }
            return force ? "Deletes untracked files" : nil
        case "checkout", "restore":
            return options.contains(".") ? "Throws away uncommitted work" : nil
        case "branch":
            return options.contains("-D") ? "Deletes a branch" : nil
        case "stash":
            return options.first == "drop" || options.first == "clear" ? "Deletes stashed work" : nil
        default:
            return nil
        }
    }

    private static func basename(_ word: String) -> String {
        word.split(separator: "/").last.map(String.init) ?? word
    }

    /// The words of each simple command: split at ; & | ( ) and newlines outside
    /// quotes, with leading VAR=value and wrappers like `env`, `time` or `xargs` dropped.
    // swiftlint:disable:next function_body_length
    static func simpleCommands(_ command: String) -> [[String]] {
        var commands: [[String]] = []
        var words: [String] = []
        var word = ""
        var inWord = false
        var quote: Character?
        var escaped = false

        func endWord() {
            if inWord { words.append(word) }
            word = ""
            inWord = false
        }
        func endCommand() {
            endWord()
            if !words.isEmpty { commands.append(words) }
            words = []
        }

        for char in command {
            if escaped {
                word.append(char)
                inWord = true
                escaped = false
                continue
            }
            if let open = quote {
                if char == open {
                    quote = nil
                } else if char == "\\" && open == "\"" {
                    escaped = true
                } else {
                    word.append(char)
                }
                continue
            }
            switch char {
            case "\\":
                escaped = true
            case "'", "\"":
                quote = char
                inWord = true
            case " ", "\t":
                endWord()
            case ";", "&", "|", "(", ")", "\n", "`", "{", "}":
                endCommand()
            default:
                word.append(char)
                inWord = true
            }
        }
        endCommand()

        let wrappers: Set<String> = ["env", "time", "nohup", "nice", "command", "exec", "xargs", "builtin", "caffeinate", "then", "do", "else", "!"]
        return commands.map { words in
            var rest = words[...]
            while let first = rest.first {
                let isAssignment = first.contains("=") && !first.hasPrefix("=") && first.first?.isLetter == true
                    && !first.hasPrefix("-")
                if isAssignment || wrappers.contains(first) || (first.hasPrefix("-") && rest.startIndex != words.startIndex) {
                    rest = rest.dropFirst()
                } else {
                    break
                }
            }
            return Array(rest)
        }.filter { !$0.isEmpty }
    }
}
