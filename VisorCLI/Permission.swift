import Foundation

// Claude Code's PermissionRequest hook: ask the notch, print what it decided.

/// Asks the running Visor; nil when it isn't listening or doesn't answer.
func askCockpit(_ request: Cockpit.Request) -> Cockpit.Decision? {
    guard let fd = UnixSocket.connect(to: Cockpit.socketPath()) else { return nil }
    defer { close(fd) }
    // Visor answers by its own deadline; this is only in case it hangs.
    UnixSocket.setReadTimeout(fd, seconds: Int(Cockpit.maxWait) + 15)
    guard let line = UnixSocket.line(request), UnixSocket.writeAll(fd, line),
          let reply = UnixSocket.readLine(fd, limit: 4096),
          let answer = try? JSONDecoder().decode(Cockpit.Answer.self, from: reply) else { return nil }
    return answer.decision
}

/// Prints nothing unless the notch allowed or denied, so on anything else
/// (Visor not running, the cockpit off, no answer in time) Claude Code asks
/// in the terminal as it always has.
func permissionRequest(_ hook: [String: Any], session: String?, terminal: String?) -> Never {
    let tool = hook["tool_name"] as? String ?? ""
    let input = hook["tool_input"] as? [String: Any] ?? [:]
    guard !tool.isEmpty, Cockpit.handles(tool: tool) else { exit(0) }
    let project = folderName(hook["cwd"] as? String)
    let described = ToolSummary.describe(tool: tool, input: input)
    let request = Cockpit.Request(session: session ?? "claude:\(project)", source: "claude", project: project, app: terminal,
                                  tool: tool, summary: described.summary, detail: described.detail)
    guard let decision = askCockpit(request), let output = Cockpit.hookOutput(decision, tool: tool, input: input) else { exit(0) }
    FileHandle.standardOutput.write(output)
    FileHandle.standardOutput.write(Data("\n".utf8))
    exit(0)
}
