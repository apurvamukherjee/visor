// Run from the repo root:
//   swiftc -parse-as-library Visor/models/VisorCommand.swift scripts/check-command.swift -o /tmp/check-command \
//     && /tmp/check-command

import Foundation

@main
enum CheckCommand {
    static func parse(_ link: String) -> VisorCommand? {
        URL(string: link).flatMap(VisorCommand.init(url:))
    }

    static func main() {
        precondition(parse("visor://notify?title=Build%20done&style=success&sound=1")
            == .notify(title: "Build done", subtitle: nil, symbol: nil, style: .success, sound: true))
        precondition(parse("visor://notify") == nil)
        precondition(parse("https://notify?title=x") == nil)
        precondition(parse("visor://nope?title=x") == nil)

        // Text is capped, so a link can't fill the notch.
        if case let .notify(title, _, _, _, _) = parse("visor://notify?title=" + String(repeating: "a", count: 500)) {
            precondition(title.count == VisorCommand.maxText)
        } else { preconditionFailure() }

        precondition(parse("visor://progress?id=b&value=0.4") == .progress(id: "b", progress: .value(0.4), title: nil))
        precondition(parse("visor://progress?id=b&value=7") == .progress(id: "b", progress: .value(1), title: nil))
        precondition(parse("visor://progress?id=b&value=done") == .progress(id: "b", progress: .done, title: nil))
        precondition(parse("visor://progress?id=b&value=nan") == nil)

        precondition(parse("visor://agent?id=s1&source=claude&event=waiting&project=visor")
            == .agent(id: "s1", source: "claude", event: .waiting, project: "visor", message: nil, app: nil))
        precondition(parse("visor://agent?id=s1&event=dance") == nil)
        precondition(parse("visor://agent?id=s1&source=claude&event=working&tool=Bash&message=npm%20test")
            == .agent(id: "s1", source: "claude", event: .working, project: nil, message: "npm test", app: nil, tool: "Bash"))

        precondition(parse("visor://timer?minutes=25") == .timer(minutes: 25))
        precondition(parse("visor://timer?minutes=0") == nil)
        precondition(parse("visor://timer/cancel") == .timer(minutes: nil))
        precondition(parse("visor://task?text=call%20bank%20tomorrow") == .addTask(text: "call bank tomorrow"))
        precondition(parse("visor://open/shelf") == .open(tab: .shelf))
        precondition(parse("visor://open?tab=dev") == .open(tab: .dev))
        precondition(parse("visor://settings/media#edge-glow") == .settings(pane: "media", anchor: "edge-glow"))
        precondition(parse("visor://settings") == .settings(pane: nil, anchor: nil))

        // What the CLI sends reads back as the same command.
        let commands: [VisorCommand] = [
            .notify(title: "a & b = c?", subtitle: "100% #1", symbol: "hammer", style: .error, sound: false),
            .progress(id: "build", progress: .value(0.25), title: "npm test"),
            .progress(id: "build", progress: .failed, title: nil),
            .progress(id: "npm test", progress: .busy, title: "npm test"),
            .agent(id: "x/y z", source: "codex", event: .done, project: "my app", message: "ok", app: "com.apple.Terminal"),
            .agent(id: "s", source: "claude", event: .working, project: nil, message: "ContentView.swift", app: nil, tool: "Edit"),
            .timer(minutes: 5), .timer(minutes: nil), .addTask(text: "ship it !!"),
            .open(tab: .dev), .peek, .joinMeeting, .settings(pane: "shelf", anchor: "clipboard"),
        ]
        for command in commands {
            precondition(command.url.flatMap(VisorCommand.init(url:)) == command, "round trip: \(command)")
        }
        print("command checks passed")
    }
}
