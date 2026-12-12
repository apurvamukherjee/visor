import SwiftUI
import WidgetKit

/// Every server of yours listening on localhost, each a click from the browser.
struct ServersWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: WidgetKinds.servers, intent: ThemeConfiguration.self, provider: ThemedProvider()) { entry in
            ServersWidgetView(entry: entry)
        }
        .configurationDisplayName("Local Servers")
        .description("What's listening on localhost, with its port, folder and process.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

struct ServersWidgetView: View {
    let entry: VisorEntry
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var mode

    private var style: ThemeStyle { ThemeStyle.resolve(entry.theme, mode: mode) }
    private var running: Bool { entry.snapshot?.appRunning == true }
    private var servers: [WidgetSnapshot.Server] { running ? entry.snapshot?.servers ?? [] : [] }

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            WidgetHeading(title: "Servers", symbol: "server.rack", style: style) {
                if !servers.isEmpty { CountBadge(text: "\(servers.count)", color: style.done) }
            }
            if !running {
                EmptyNote(snapshot: entry.snapshot, idle: "", style: style)
            } else if servers.isEmpty {
                Text("Nothing is listening on localhost.")
                    .font(.system(size: 11))
                    .foregroundStyle(style.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            } else if family == .systemSmall {
                smallList
            } else {
                let rows = family == .systemLarge ? 9 : 3
                ForEach(servers.prefix(rows)) { ServerLine(server: $0, style: style) }
                if servers.count > rows {
                    Text("+\(servers.count - rows) more")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(style.secondary)
                }
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .themed(entry.theme, style: style)
        .widgetURL(devTabURL)
    }

    /// Small widgets take one click, so ports are listed without buttons.
    private var smallList: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(servers.prefix(4)) { server in
                HStack(spacing: 5) {
                    Circle().fill(style.done).frame(width: 5, height: 5).widgetAccentable()
                    Text(":\(String(server.port))")
                        .font(.system(size: 13, weight: .semibold).monospacedDigit())
                        .foregroundStyle(style.primary)
                    Text(server.folder ?? server.process)
                        .font(.system(size: 10))
                        .foregroundStyle(style.secondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
        }
    }
}
