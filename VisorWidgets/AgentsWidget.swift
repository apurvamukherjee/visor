import SwiftUI
import WidgetKit

/// Claude Code and Codex sessions, with the one that needs you on top.
struct AgentsWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: WidgetKinds.agents, intent: AgentsConfiguration.self, provider: AgentsProvider()) { entry in
            AgentsWidgetView(entry: entry)
        }
        .configurationDisplayName("Coding Agents")
        .description("Claude Code and Codex sessions from Visor, and which one needs you.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

struct AgentsWidgetView: View {
    let entry: VisorEntry
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var mode

    private var style: ThemeStyle { ThemeStyle.resolve(entry.theme, mode: mode) }

    private var lists: (live: [WidgetSnapshot.Item], history: [WidgetSnapshot.Item]) {
        entry.snapshot?.ordered(at: entry.date, where: entry.agents.includes) ?? (live: [], history: [])
    }

    var body: some View {
        Group {
            switch family {
            case .systemSmall: small
            default: list(rows: family == .systemLarge ? 8 : 3)
            }
        }
        .themed(entry.theme, style: style)
        .widgetURL(devTabURL)
    }

    private var symbol: String {
        entry.agents == .codex ? "terminal.fill" : "sparkles"
    }

    private var waitingCount: Int { lists.live.filter { $0.state == .waiting }.count }

    @ViewBuilder private var badge: some View {
        if waitingCount > 0 {
            CountBadge(text: "\(waitingCount) waiting", color: style.waiting)
        } else if !lists.live.isEmpty {
            CountBadge(text: "\(lists.live.count) live", color: style.working)
        }
    }

    // MARK: Small

    private var small: some View {
        VStack(alignment: .leading, spacing: 6) {
            WidgetHeading(title: entry.agents.heading, symbol: symbol, style: style)
            if let top = lists.live.first ?? lists.history.first {
                Spacer(minLength: 0)
                let live = lists.live.first != nil
                StateGlyph(item: top, style: style, size: 26, live: live)
                VStack(alignment: .leading, spacing: 1) {
                    Text(live ? top.stateText : "Last: \(top.stateText.lowercased())")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(top.state == .waiting && live ? style.waiting : style.primary)
                    Text(top.title.isEmpty ? top.agentName : top.title)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(style.primary.opacity(0.85))
                        .lineLimit(1)
                        .truncationMode(.middle)
                    HStack(spacing: 4) {
                        Text(top.agentName)
                        Text("·")
                        Text(live ? top.startedAt : top.updatedAt, style: .relative)
                    }
                    .font(.system(size: 10))
                    .foregroundStyle(style.secondary)
                    .lineLimit(1)
                }
                if lists.live.count > 1 {
                    Text("+\(lists.live.count - 1) more")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(style.accent)
                }
            } else {
                EmptyNote(snapshot: entry.snapshot, idle: "No sessions", style: style)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    // MARK: Medium and large

    private func list(rows: Int) -> some View {
        let live = lists.live.prefix(rows)
        let history = lists.history.prefix(max(0, rows - live.count))
        return VStack(alignment: .leading, spacing: 5) {
            WidgetHeading(title: entry.agents.heading, symbol: symbol, style: style) { badge }
            if live.isEmpty && history.isEmpty {
                EmptyNote(snapshot: entry.snapshot, idle: "No agent sessions yet", style: style)
            } else {
                ForEach(Array(live)) { ActivityLine(item: $0, style: style, live: true, showMessage: family == .systemLarge || $0.state == .waiting) }
                if !history.isEmpty && family == .systemLarge && !live.isEmpty {
                    Text("Earlier")
                        .font(.system(size: 9, weight: .semibold))
                        .textCase(.uppercase)
                        .foregroundStyle(style.secondary)
                        .padding(.top, 2)
                }
                ForEach(Array(history)) { ActivityLine(item: $0, style: style, live: false, showMessage: family == .systemLarge) }
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}
