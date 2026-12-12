import SwiftUI
import WidgetKit

struct VisorEntry: TimelineEntry {
    let date: Date
    /// Nil until Visor has written one: it hasn't run since the widgets arrived.
    let snapshot: WidgetSnapshot?
    let theme: WidgetTheme
    var agents: AgentFilter = .all
}

/// One timeline for every widget: the snapshot as it is now, then an entry at
/// each moment a live item would leave the notch, so rows drop off on time
/// without the app having to reload anything.
enum VisorTimeline {
    /// A backstop: read the file again this often, in case a reload was rationed away.
    private static let refresh: TimeInterval = 15 * 60
    private static let maxEntries = 8

    static func entry(theme: WidgetTheme, agents: AgentFilter = .all, preview: Bool) -> VisorEntry {
        let snapshot = WidgetSnapshot.load()
        // The widget gallery shows a sample until there is something real to show.
        if preview, snapshot?.items.isEmpty ?? true, snapshot?.servers.isEmpty ?? true {
            return VisorEntry(date: .now, snapshot: .sample, theme: theme, agents: agents)
        }
        return VisorEntry(date: .now, snapshot: snapshot, theme: theme, agents: agents)
    }

    static func timeline(theme: WidgetTheme, agents: AgentFilter = .all) -> Timeline<VisorEntry> {
        let now = Date()
        let snapshot = WidgetSnapshot.load()
        var dates = [now]
        if let snapshot, snapshot.appRunning {
            let expiries = snapshot.items.filter { $0.isLive(at: now) }.map(\.expiresAt).filter { $0 > now }
            dates += Set(expiries).sorted().prefix(maxEntries - 1)
        }
        let entries = dates.map { VisorEntry(date: $0, snapshot: snapshot, theme: theme, agents: agents) }
        return Timeline(entries: entries, policy: .after(now.addingTimeInterval(refresh)))
    }
}

struct AgentsProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> VisorEntry {
        VisorEntry(date: .now, snapshot: .sample, theme: .glass)
    }

    func snapshot(for configuration: AgentsConfiguration, in context: Context) async -> VisorEntry {
        VisorTimeline.entry(theme: configuration.theme, agents: configuration.agents, preview: context.isPreview)
    }

    func timeline(for configuration: AgentsConfiguration, in context: Context) async -> Timeline<VisorEntry> {
        VisorTimeline.timeline(theme: configuration.theme, agents: configuration.agents)
    }
}

struct ThemedProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> VisorEntry {
        VisorEntry(date: .now, snapshot: .sample, theme: .glass)
    }

    func snapshot(for configuration: ThemeConfiguration, in context: Context) async -> VisorEntry {
        VisorTimeline.entry(theme: configuration.theme, preview: context.isPreview)
    }

    func timeline(for configuration: ThemeConfiguration, in context: Context) async -> Timeline<VisorEntry> {
        VisorTimeline.timeline(theme: configuration.theme)
    }
}

extension WidgetSnapshot {
    /// What the gallery shows before Visor has seen any real work.
    static var sample: WidgetSnapshot {
        let now = Date()
        func item(_ id: String, _ kind: Item.Kind, _ source: String?, _ title: String, _ message: String?,
                  _ state: Item.State, fraction: Double? = nil, minutes: Double, live: Bool = true) -> Item {
            Item(id: id, kind: kind, source: source, title: title, message: message, state: state, fraction: fraction,
                 startedAt: now.addingTimeInterval(-minutes * 60), updatedAt: now, expiresAt: now.addingTimeInterval(3600), isLive: live)
        }
        return WidgetSnapshot(
            writtenAt: now,
            appRunning: true,
            items: [
                item("a", .agent, "claude", "visor-mac-island", "Claude needs your permission to use Bash", .waiting, minutes: 12),
                item("b", .progress, nil, "xcodebuild Release", nil, .running, fraction: 0.62, minutes: 3),
                item("c", .agent, "codex", "api-server", nil, .running, minutes: 26),
                item("d", .progress, nil, "npm test", nil, .done, minutes: 41, live: false),
                item("e", .agent, "claude", "website", "Done: the hero section is responsive", .done, minutes: 58, live: false),
            ],
            servers: [
                Server(port: 3000, process: "node", folder: "website"),
                Server(port: 5173, process: "Python", folder: "dashboard"),
                Server(port: 8080, process: "java", folder: nil),
            ],
            serversReadAt: now
        )
    }
}
