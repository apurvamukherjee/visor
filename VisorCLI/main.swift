import AppKit

// `visor`: tells the running Visor what's happening, from a shell, a build
// script or a coding agent's hooks. Each command becomes one `visor://` link
// (VisorCommand, shared with the app) opened without taking focus.

let usage = """
usage:
  visor notify <title> [--subtitle text] [--symbol sf-symbol] [--style info|success|error] [--sound]
  visor progress <0…1|busy|done|failed> [--id id] [--title text]
  visor run [--title text] [--sound] -- <command> [args…]
  visor agent <claude|codex|generic> [working|waiting|done|failed|end] [--id id] [--project name] [--message text] [--tool name]
  visor timer <minutes|cancel>
  visor task <text…>            e.g. visor task review the PR tomorrow 10am !!
  visor open [home|shelf|dev]
  visor peek | visor join | visor settings [pane]
  visor shell-init zsh          in ~/.zshrc: eval "$(visor shell-init zsh)" reports long commands
"""

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("visor: \(message)\n\n\(usage)\n".utf8))
    exit(64)
}

// MARK: - Arguments

/// Splits `--name value` options and `--flag`s from the positional words.
struct Arguments {
    var words: [String] = []
    var options: [String: String] = [:]
    var flags: Set<String> = []

    init(_ raw: ArraySlice<String>, flags known: Set<String>) {
        var rest = raw[...]
        while let next = rest.popFirst() {
            if next.hasPrefix("--"), next.count > 2 {
                let name = String(next.dropFirst(2))
                if known.contains(name) {
                    flags.insert(name)
                } else if let value = rest.popFirst() {
                    options[name] = value
                } else {
                    fail("--\(name) needs a value")
                }
            } else {
                words.append(next)
            }
        }
    }
}

// MARK: - Sending

/// The Visor.app this tool sits in, so a link reaches this copy of Visor
/// even when another build is registered for `visor://`.
let hostApp: URL? = {
    let binary = URL(fileURLWithPath: CommandLine.arguments[0]).resolvingSymlinksInPath()
    let app = binary.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    return app.pathExtension == "app" ? app : nil
}()

func send(_ command: VisorCommand) {
    guard let url = command.url else { fail("couldn't build the link") }
    let configuration = NSWorkspace.OpenConfiguration()
    configuration.activates = false
    configuration.addsToRecentItems = false
    let done = DispatchSemaphore(value: 0)
    var failure: Error?
    let finish: (Any?, Error?) -> Void = { _, error in
        failure = error
        done.signal()
    }
    if let hostApp {
        NSWorkspace.shared.open([url], withApplicationAt: hostApp, configuration: configuration, completionHandler: finish)
    } else {
        NSWorkspace.shared.open(url, configuration: configuration, completionHandler: finish)
    }
    if done.wait(timeout: .now() + 5) == .timedOut {
        FileHandle.standardError.write(Data("visor: Visor didn't answer\n".utf8))
    } else if let failure {
        FileHandle.standardError.write(Data("visor: \(failure.localizedDescription)\n".utf8))
    }
}

// MARK: - Context

/// The terminal or editor this shell runs in, so a click in the notch can bring it forward.
func hostTerminal() -> String? {
    let env = ProcessInfo.processInfo.environment
    if let bundle = env["__CFBundleIdentifier"], !bundle.isEmpty { return bundle }
    return switch env["TERM_PROGRAM"] {
    case "Apple_Terminal": "com.apple.Terminal"
    case "iTerm.app": "com.googlecode.iterm2"
    case "vscode": "com.microsoft.VSCode"
    case "WarpTerminal": "dev.warp.Warp-Stable"
    case "ghostty": "com.mitchellh.ghostty"
    default: nil
    }
}

func folderName(_ path: String?) -> String {
    let path = path ?? FileManager.default.currentDirectoryPath
    return URL(fileURLWithPath: path).lastPathComponent
}

func readJSON(_ data: Data) -> [String: Any] {
    (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
}

// MARK: - Commands

func agent(_ args: Arguments) {
    guard let source = args.words.first?.lowercased() else { fail("which agent? claude, codex or generic") }
    var event = args.words.dropFirst().first.flatMap(VisorCommand.AgentEvent.init(rawValue:))
    var id = args.options["id"]
    var project = args.options["project"]
    var message = args.options["message"]
    var tool = args.options["tool"]

    switch source {
    case "claude":
        // Claude Code hands each hook its event as JSON on stdin.
        let hook = isatty(STDIN_FILENO) == 0 ? readJSON(FileHandle.standardInput.readDataToEndOfFile()) : [:]
        id = id ?? hook["session_id"] as? String
        project = project ?? folderName(hook["cwd"] as? String)
        message = message ?? hook["message"] as? String
        if event == nil {
            switch hook["hook_event_name"] as? String {
            case "PermissionRequest":
                permissionRequest(hook, session: id, terminal: hostTerminal())
            case "PostToolUse":
                // The tool just used, for the trail in the notch.
                event = .working
                if let name = hook["tool_name"] as? String {
                    tool = name
                    message = message ?? ToolSummary.trailLine(tool: name, input: hook["tool_input"] as? [String: Any] ?? [:])
                }
            case "UserPromptSubmit", "SessionStart": event = .working
            case "Notification":
                // Only a question or a permission needs you; the idle nudge after
                // a finished turn would hold the notch for nothing.
                let kind = hook["notification_type"] as? String
                let idle = kind == "idle_prompt" || (message ?? "").localizedCaseInsensitiveContains("waiting for your input")
                if idle { exit(0) }
                event = .waiting
            case "Stop": event = .done
            case "SessionEnd": event = .end
            default: exit(0)
            }
        }
    case "codex":
        // Codex's `notify` passes one JSON argument when a turn completes.
        let payload = args.words.dropFirst().last.map { readJSON(Data($0.utf8)) } ?? [:]
        if payload["type"] as? String == "agent-turn-complete" || event == nil { event = .done }
        id = id ?? (payload["thread-id"] as? String) ?? (payload["turn-id"] as? String)
        project = project ?? folderName(payload["cwd"] as? String)
        message = message ?? (payload["last-assistant-message"] as? String)
    default:
        project = project ?? folderName(nil)
    }

    guard let event else { fail("which event? working, waiting, done, failed or end") }
    let key = id ?? "\(source):\(project ?? folderName(nil))"
    send(.agent(id: key, source: source, event: event, project: project, message: message, app: hostTerminal(), tool: tool))
}

func run(_ raw: ArraySlice<String>) -> Never {
    guard let split = raw.firstIndex(of: "--") else { fail("put the command after --, e.g. visor run -- npm test") }
    let args = Arguments(raw[..<split], flags: ["sound"])
    let command = Array(raw[raw.index(after: split)...])
    guard !command.isEmpty else { fail("nothing to run after --") }

    let title = args.options["title"] ?? command.joined(separator: " ")
    let id = args.options["id"] ?? title
    send(.progress(id: id, progress: .busy, title: title))

    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
    process.arguments = command
    // Ctrl-C reaches the command (same process group); this tool stays to report how it ended.
    signal(SIGINT) { _ in }
    let started = Date()
    do {
        try process.run()
    } catch {
        send(.progress(id: id, progress: .failed, title: "\(title) · couldn't start"))
        fail("couldn't start \(command[0]): \(error.localizedDescription)")
    }
    process.waitUntilExit()

    let status = process.terminationReason == .uncaughtSignal ? 128 + process.terminationStatus : process.terminationStatus
    let seconds = Int(Date().timeIntervalSince(started).rounded())
    ended(id: id, title: title, status: status, seconds: seconds, sound: args.flags.contains("sound"))
    exit(status)
}

func ended(id: String, title: String, status: Int32, seconds: Int, sound: Bool) {
    let took = seconds < 60 ? "\(seconds)s" : "\(seconds / 60)m \(seconds % 60)s"
    let ok = status == 0
    send(.progress(id: id, progress: ok ? .done : .failed, title: ok ? "\(title) · \(took)" : "\(title) · failed (\(status)) · \(took)"))
    // A quick success needs no banner; a failure or a long run does.
    if !ok || seconds >= 10 {
        send(.notify(title: ok ? "Done: \(title)" : "Failed: \(title)", subtitle: ok ? took : "exit \(status) · \(took)",
                     symbol: nil, style: ok ? .success : .error, sound: sound))
    }
}

// MARK: - Shell hook

/// Full-screen and interactive programs: a long run of these is someone at work, not a job to report.
let interactive = [
    "vim", "nvim", "vi", "nano", "emacs", "hx", "micro", "less", "more", "man", "ssh", "mosh", "telnet",
    "top", "htop", "btop", "watch", "tail", "tmux", "screen", "zellij", "fzf", "lazygit", "tig",
    "claude", "codex", "python", "python3", "ipython", "node", "bun", "deno", "irb", "ruby", "swift",
    "psql", "mysql", "sqlite3", "redis-cli", "mongosh", "ghci", "lua", "R", "su", "visor",
]

func zshQuoted(_ text: String) -> String {
    "'" + text.replacingOccurrences(of: "'", with: "'\\''") + "'"
}

/// The zsh code `eval "$(visor shell-init zsh)"` runs: any command still going after
/// 10 seconds shows as busy, then how it ended, without typing `visor run --`.
func shellInit() -> String {
    let arg0 = CommandLine.arguments[0]
    let tool = zshQuoted(arg0.contains("/") ? arg0 : "visor")
    return """
    zmodload zsh/datetime 2>/dev/null
    typeset -ga _visor_skip=(\(interactive.map(zshQuoted).joined(separator: " ")))
    typeset -g _visor_cmd= _visor_start= _visor_timer=
    _visor_preexec() {
      [[ -n $1 ]] || return
      local first=${${(z)1}[1]}
      (( ${_visor_skip[(Ie)${first:t}]} )) && return
      _visor_cmd=$1 _visor_start=$EPOCHSECONDS
      # Report only once it has run a while; precmd cancels this if it ends first.
      ( sleep 10 && \(tool) progress busy --id "shell-$$" --title "$1" ) &!
      _visor_timer=$!
    }
    _visor_precmd() {
      local st=$?
      [[ -z $_visor_cmd ]] && return
      # A timer that's already gone has fired, so the notch is showing this command.
      kill $_visor_timer 2>/dev/null || \(tool) shell-end $st $(( EPOCHSECONDS - _visor_start )) "shell-$$" "$_visor_cmd" &!
      _visor_cmd=
    }
    autoload -Uz add-zsh-hook
    add-zsh-hook preexec _visor_preexec
    add-zsh-hook precmd _visor_precmd
    """
}

// MARK: - Main

let all = CommandLine.arguments.dropFirst()
guard let verb = all.first else { print(usage); exit(0) }
let rest = all.dropFirst()

switch verb {
case "notify":
    let args = Arguments(rest, flags: ["sound"])
    guard !args.words.isEmpty else { fail("notify needs a title") }
    guard let style = VisorCommand.Style(rawValue: args.options["style"] ?? "info") else { fail("style is info, success or error") }
    send(.notify(title: args.words.joined(separator: " "), subtitle: args.options["subtitle"],
                 symbol: args.options["symbol"], style: style, sound: args.flags.contains("sound")))
case "progress":
    let args = Arguments(rest, flags: [])
    guard let value = args.words.first else { fail("progress needs a value") }
    let progress: VisorCommand.Progress
    switch value.lowercased() {
    case "busy", "start": progress = .busy
    case "done": progress = .done
    case "failed", "fail": progress = .failed
    default:
        guard let number = Double(value) else { fail("progress is a number from 0 to 1, busy, done or failed") }
        progress = .value(min(max(number, 0), 1))
    }
    send(.progress(id: args.options["id"] ?? folderName(nil), progress: progress, title: args.options["title"]))
case "run":
    run(rest)
case "agent":
    agent(Arguments(rest, flags: []))
case "timer":
    guard let value = rest.first else { fail("timer needs minutes or cancel") }
    if value == "cancel" {
        send(.timer(minutes: nil))
    } else if let minutes = Int(value), (1 ... 600).contains(minutes) {
        send(.timer(minutes: minutes))
    } else {
        fail("timer takes 1 to 600 minutes")
    }
case "task":
    guard !rest.isEmpty else { fail("task needs some text") }
    send(.addTask(text: rest.joined(separator: " ")))
case "open":
    guard let tab = VisorCommand.Tab(rawValue: rest.first ?? "home") else { fail("open home, shelf or dev") }
    send(.open(tab: tab))
case "peek":
    send(.peek)
case "join":
    send(.joinMeeting)
case "settings":
    send(.settings(pane: rest.first, anchor: nil))
case "shell-init":
    guard rest.first == "zsh" else { fail("shell-init supports zsh") }
    print(shellInit())
case "shell-end":
    // Sent by the shell-init hook: <status> <seconds> <id> <command…>
    let parts = Array(rest)
    guard parts.count >= 4, let status = Int32(parts[0]), let seconds = Int(parts[1]) else { fail("shell-end is for the shell hook") }
    ended(id: parts[2], title: parts[3...].joined(separator: " "), status: status, seconds: seconds, sound: false)
case "help", "-h", "--help":
    print(usage)
default:
    fail("unknown command \(verb)")
}
