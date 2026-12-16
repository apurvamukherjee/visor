import Foundation

// Foundation only, so scripts/check-command.swift can compile it alone.

/// Everything that reaches Visor from outside: `visor://` links, the `visor`
/// command-line tool, Shortcuts and agent hooks all become one of these, so
/// each is handled in one place (CommandCenter).
///
/// Any web page can open a `visor://` link, so nothing here deletes, kills or
/// reads files, and text is capped.
enum VisorCommand: Equatable {
    enum Style: String { case info, success, error }
    enum AgentEvent: String { case working, waiting, done, failed, end }
    enum Tab: String { case home, shelf, dev, cast }
    enum Progress: Equatable {
        /// Running, with no fraction to show.
        case busy
        case value(Double)
        case done
        case failed
    }

    case notify(title: String, subtitle: String?, symbol: String?, style: Style, sound: Bool)
    case progress(id: String, progress: Progress, title: String?)
    /// `tool` is the tool the agent just used (Bash, Edit…), for the notch's trail.
    case agent(id: String, source: String, event: AgentEvent, project: String?, message: String?, app: String?, tool: String? = nil)
    case timer(minutes: Int?)
    case addTask(text: String)
    case open(tab: Tab)
    case peek
    case joinMeeting
    case settings(pane: String?, anchor: String?)

    static let scheme = "visor"
    static let maxText = 140

    // swiftlint:disable:next cyclomatic_complexity function_body_length
    init?(url: URL) {
        guard url.scheme?.lowercased() == Self.scheme,
              let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        var query: [String: String] = [:]
        for item in parts.queryItems ?? [] where query[item.name] == nil {
            query[item.name] = item.value
        }
        func text(_ key: String) -> String? {
            guard let value = query[key]?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else { return nil }
            return String(value.prefix(Self.maxText))
        }
        // An id keys an activity; keep it short and printable.
        func identifier(_ key: String) -> String? {
            guard let value = text(key) else { return nil }
            return String(value.unicodeScalars.filter { !CharacterSet.controlCharacters.contains($0) }.prefix(64))
        }

        switch (parts.host ?? "").lowercased() {
        case "notify":
            guard let title = text("title") else { return nil }
            self = .notify(
                title: title,
                subtitle: text("subtitle"),
                symbol: text("symbol"),
                style: text("style").flatMap(Style.init(rawValue:)) ?? .info,
                sound: Self.flag(query["sound"])
            )
        case "progress":
            guard let id = identifier("id"), let raw = text("value") else { return nil }
            let progress: Progress
            switch raw.lowercased() {
            case "busy", "start": progress = .busy
            case "done": progress = .done
            case "failed", "fail", "error": progress = .failed
            default:
                guard let number = Double(raw), number.isFinite else { return nil }
                progress = .value(min(max(number, 0), 1))
            }
            self = .progress(id: id, progress: progress, title: text("title"))
        case "agent":
            guard let id = identifier("id"), let event = text("event").flatMap(AgentEvent.init(rawValue:)) else { return nil }
            self = .agent(
                id: id,
                source: text("source") ?? "generic",
                event: event,
                project: text("project"),
                message: text("message"),
                app: identifier("app"),
                tool: identifier("tool")
            )
        case "timer":
            if let raw = text("minutes"), let minutes = Int(raw) {
                guard (1 ... 600).contains(minutes) else { return nil }
                self = .timer(minutes: minutes)
            } else if text("cancel") != nil || parts.path == "/cancel" {
                self = .timer(minutes: nil)
            } else {
                return nil
            }
        case "task":
            guard let task = text("text") else { return nil }
            self = .addTask(text: task)
        case "open":
            let name = text("tab") ?? parts.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            self = .open(tab: Tab(rawValue: name.lowercased()) ?? .home)
        case "peek":
            self = .peek
        case "join":
            self = .joinMeeting
        case "settings":
            let pane = parts.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            self = .settings(pane: pane.isEmpty ? nil : pane.lowercased(), anchor: parts.fragment)
        default:
            return nil
        }
    }

    /// The link that stands for this command, as the CLI sends it.
    var url: URL? {
        var parts = URLComponents()
        parts.scheme = Self.scheme
        var items: [(String, String?)] = []
        switch self {
        case let .notify(title, subtitle, symbol, style, sound):
            parts.host = "notify"
            items = [("title", title), ("subtitle", subtitle), ("symbol", symbol), ("style", style.rawValue), ("sound", sound ? "1" : nil)]
        case let .progress(id, progress, title):
            parts.host = "progress"
            let value: String = switch progress {
            case .busy: "busy"
            case let .value(number): String(number)
            case .done: "done"
            case .failed: "failed"
            }
            items = [("id", id), ("value", value), ("title", title)]
        case let .agent(id, source, event, project, message, app, tool):
            parts.host = "agent"
            items = [("id", id), ("source", source), ("event", event.rawValue), ("project", project), ("message", message), ("app", app),
                     ("tool", tool)]
        case let .timer(minutes):
            parts.host = "timer"
            items = [minutes.map { ("minutes", String($0)) } ?? ("cancel", "1")]
        case let .addTask(text):
            parts.host = "task"
            items = [("text", text)]
        case let .open(tab):
            parts.host = "open"
            items = [("tab", tab.rawValue)]
        case .peek:
            parts.host = "peek"
        case .joinMeeting:
            parts.host = "join"
        case let .settings(pane, anchor):
            parts.host = "settings"
            parts.path = pane.map { "/" + $0 } ?? ""
            parts.fragment = anchor
        }
        let present = items.compactMap { name, value in value.map { URLQueryItem(name: name, value: $0) } }
        parts.queryItems = present.isEmpty ? nil : present
        return parts.url
    }

    private static func flag(_ value: String?) -> Bool {
        guard let value = value?.lowercased() else { return false }
        return ["1", "true", "yes", ""].contains(value)
    }
}
