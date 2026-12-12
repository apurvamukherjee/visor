import AppIntents
import WidgetKit

/// Which coding agents the agents widget lists.
enum AgentFilter: String, AppEnum, CaseIterable {
    case all
    case claude
    case codex

    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Agents"
    static var caseDisplayRepresentations: [AgentFilter: DisplayRepresentation] = [
        .all: "All agents",
        .claude: "Claude Code",
        .codex: "Codex",
    ]

    func includes(_ item: WidgetSnapshot.Item) -> Bool {
        guard item.kind == .agent else { return false }
        return switch self {
        case .all: true
        case .claude: item.source == "claude"
        case .codex: item.source == "codex"
        }
    }

    var heading: String {
        switch self {
        case .all: "Coding agents"
        case .claude: "Claude Code"
        case .codex: "Codex"
        }
    }
}

struct AgentsConfiguration: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "Coding Agents"
    static var description = IntentDescription("Your Claude Code and Codex sessions, and which one needs you.")

    @Parameter(title: "Theme", default: .glass)
    var theme: WidgetTheme

    @Parameter(title: "Show", default: .all)
    var agents: AgentFilter
}

struct ThemeConfiguration: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "Theme"
    static var description = IntentDescription("Pick how the widget looks.")

    @Parameter(title: "Theme", default: .glass)
    var theme: WidgetTheme
}
