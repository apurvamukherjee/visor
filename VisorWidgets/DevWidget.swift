import SwiftUI
import WidgetKit

/// The Dev tab on the desktop: builds and agents beside your local servers.
struct DevWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: WidgetKinds.dev, intent: ThemeConfiguration.self, provider: ThemedProvider()) { entry in
            DevWidgetView(entry: entry)
        }
        .configurationDisplayName("Dev")
        .description("Builds, coding agents and local servers, like Visor's Dev tab.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

struct DevWidgetView: View {
    let entry: VisorEntry
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var mode

    private var style: ThemeStyle { ThemeStyle.resolve(entry.theme, mode: mode) }
    private var lists: (live: [WidgetSnapshot.Item], history: [WidgetSnapshot.Item]) {
        entry.snapshot?.ordered(at: entry.date) ?? (live: [], history: [])
    }
    private var servers: [WidgetSnapshot.Server] {
        guard let snapshot = entry.snapshot, snapshot.appRunning else { return [] }
        return snapshot.servers
    }

    var body: some View {
        Group {
            switch family {
            case .systemSmall: small
            case .systemMedium: medium
            default: large
            }
        }
        .themed(entry.theme, style: style)
        .widgetURL(devTabURL)
    }

    // MARK: Small: three counts

    private var small: some View {
        let agents = lists.live.filter { $0.kind == .agent }
        let waiting = agents.filter { $0.state == .waiting }.count
        let builds = lists.live.filter { $0.kind == .progress && $0.state == .running }.count
        return VStack(alignment: .leading, spacing: 8) {
            WidgetHeading(title: "Dev", symbol: "chevron.left.forwardslash.chevron.right", style: style)
            if entry.snapshot?.appRunning == true {
                Spacer(minLength: 0)
                if waiting > 0 {
                    stat("\(waiting)", "need you", symbol: "hand.raised.fill", color: style.waiting)
                } else {
                    stat("\(agents.count)", agents.count == 1 ? "agent" : "agents", symbol: "sparkles", color: style.working)
                }
                stat("\(builds)", builds == 1 ? "build running" : "builds running", symbol: "hammer.fill", color: style.accent)
                stat("\(servers.count)", servers.count == 1 ? "server" : "servers", symbol: "server.rack", color: style.done)
            } else {
                EmptyNote(snapshot: entry.snapshot, idle: "", style: style)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func stat(_ value: String, _ label: String, symbol: String, color: Color) -> some View {
        HStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(color)
                .frame(width: 14)
                .widgetAccentable()
            Text(value)
                .font(.system(size: 17, weight: .bold).monospacedDigit())
                .foregroundStyle(style.primary)
            Text(label)
                .font(.system(size: 11))
                .foregroundStyle(style.secondary)
                .lineLimit(1)
        }
    }

    // MARK: Medium: two columns

    private var medium: some View {
        HStack(alignment: .top, spacing: 10) {
            column(title: "Activity", symbol: "sparkles") { activity(rows: 3, messages: false) }
            Rectangle().fill(style.divider).frame(width: 0.5)
            column(title: "Servers", symbol: "server.rack") { serverRows(3, open: false) }
        }
    }

    // MARK: Large: stacked, like the Dev tab

    private var large: some View {
        VStack(alignment: .leading, spacing: 8) {
            column(title: "Activity", symbol: "sparkles") { activity(rows: 5, messages: true) }
            Rectangle().fill(style.divider).frame(height: 0.5)
            column(title: "Servers", symbol: "server.rack") { serverRows(4, open: true) }
        }
    }

    private func column<Content: View>(title: String, symbol: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            WidgetHeading(title: title, symbol: symbol, style: style)
            content()
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    @ViewBuilder private func activity(rows: Int, messages: Bool) -> some View {
        let live = lists.live.prefix(rows)
        let history = lists.history.prefix(max(0, rows - live.count))
        if live.isEmpty && history.isEmpty {
            EmptyNote(snapshot: entry.snapshot, idle: "No builds or agents", style: style)
        } else {
            ForEach(Array(live)) { ActivityLine(item: $0, style: style, live: true, showMessage: messages) }
            ForEach(Array(history)) { ActivityLine(item: $0, style: style, live: false, showMessage: false) }
        }
    }

    @ViewBuilder private func serverRows(_ count: Int, open: Bool) -> some View {
        if servers.isEmpty {
            Text(entry.snapshot?.appRunning == true ? "Nothing is listening on localhost." : "Open Visor to see them.")
                .font(.system(size: 10))
                .foregroundStyle(style.secondary)
        } else {
            ForEach(servers.prefix(count)) { ServerLine(server: $0, style: style, showsOpen: open) }
            if servers.count > count {
                Text("+\(servers.count - count) more")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(style.secondary)
            }
        }
    }
}
