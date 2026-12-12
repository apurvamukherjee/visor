import SwiftUI
import WidgetKit

/// The link every widget opens: Visor's Dev tab in the notch.
let devTabURL = URL(string: "visor://open?tab=dev")

extension WidgetSnapshot.Item {
    /// The notch's order: something waiting on you, then a fresh result, then
    /// whatever is still running, newest first.
    var rank: Int {
        switch state {
        case .waiting: 0
        case .failed, .done: 1
        case .running: 2
        }
    }

    var label: String {
        kind == .agent ? "\(agentName) · \(title)" : title
    }

    var stateText: String {
        switch (state, kind) {
        case (.waiting, _): "Needs you"
        case (.running, .agent): "Working"
        case (.running, .progress): fraction.map { "\(Int(($0 * 100).rounded()))%" } ?? "Running"
        case (.done, _): "Done"
        case (.failed, _): "Failed"
        }
    }
}

extension WidgetSnapshot {
    /// Live items first in the notch's order, then the rest, newest first.
    func ordered(at date: Date, where include: (Item) -> Bool = { _ in true }) -> (live: [Item], history: [Item]) {
        let matching = items.filter(include)
        let live = appRunning ? matching.filter { $0.isLive(at: date) } : []
        let sortedLive = live.sorted { lhs, rhs in
            lhs.rank != rhs.rank ? lhs.rank < rhs.rank : lhs.updatedAt > rhs.updatedAt
        }
        let liveIDs = Set(live.map(\.id))
        let history = matching.filter { !liveIDs.contains($0.id) }.sorted { $0.updatedAt > $1.updatedAt }
        return (sortedLive, history)
    }
}

/// A state's mark: a ring for a build with a fraction, a symbol otherwise.
struct StateGlyph: View {
    let item: WidgetSnapshot.Item
    let style: ThemeStyle
    var size: CGFloat = 14
    /// History rows read quieter than what's live.
    var live = true

    var body: some View {
        Group {
            if item.state == .running, let fraction = item.fraction {
                ZStack {
                    Circle().stroke(style.secondary.opacity(0.35), lineWidth: 2)
                    Circle()
                        .trim(from: 0, to: fraction)
                        .stroke(style.working, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                }
                .padding(1.5)
            } else {
                Image(systemName: symbol)
                    .resizable()
                    .scaledToFit()
                    .fontWeight(.semibold)
                    .foregroundStyle(color)
            }
        }
        .frame(width: size, height: size)
        .opacity(live ? 1 : 0.7)
        .widgetAccentable()
    }

    private var symbol: String {
        switch item.state {
        case .running: item.kind == .agent ? "sparkles" : "hammer.fill"
        case .waiting: "hand.raised.fill"
        case .done: "checkmark.circle.fill"
        case .failed: "xmark.octagon.fill"
        }
    }

    private var color: Color {
        switch item.state {
        case .running: style.working
        case .waiting: style.waiting
        case .done: style.done
        case .failed: style.failed
        }
    }
}

/// A row of the activity list, like the Dev tab's.
struct ActivityLine: View {
    let item: WidgetSnapshot.Item
    let style: ThemeStyle
    let live: Bool
    var showMessage = true

    var body: some View {
        HStack(spacing: 8) {
            StateGlyph(item: item, style: style, size: 13, live: live)
            VStack(alignment: .leading, spacing: 0) {
                Text(item.label)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(live ? style.primary : style.secondary)
                if showMessage, let message = item.message, !message.isEmpty {
                    Text(message)
                        .font(.system(size: 10))
                        .foregroundStyle(style.secondary)
                }
            }
            .lineLimit(1)
            .truncationMode(.middle)
            Spacer(minLength: 4)
            if item.state == .waiting && live {
                Text("Needs you")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(style.waiting)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(style.waiting.opacity(0.18)))
                    .fixedSize()
            } else {
                Text(live ? item.startedAt : item.updatedAt, style: .relative)
                    .font(.system(size: 10).monospacedDigit())
                    .foregroundStyle(style.secondary)
                    .lineLimit(1)
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: 64, alignment: .trailing)
            }
        }
        .padding(.horizontal, 7)
        .frame(height: showMessage && item.message?.isEmpty == false ? 32 : 26)
        .background(RowBackground(style: style, highlighted: live))
    }
}

struct ServerLine: View {
    let server: WidgetSnapshot.Server
    let style: ThemeStyle
    var showsOpen = true

    var body: some View {
        HStack(spacing: 7) {
            Circle().fill(style.done).frame(width: 6, height: 6).widgetAccentable()
            Text(":\(String(server.port))")
                .font(.system(size: 12, weight: .semibold).monospacedDigit())
                .foregroundStyle(style.primary)
            HStack(spacing: 3) {
                if let folder = server.folder {
                    Text(folder).foregroundStyle(style.primary.opacity(0.75))
                    Text("·")
                }
                Text(server.process).fixedSize()
            }
            .font(.system(size: 11))
            .foregroundStyle(style.secondary)
            .lineLimit(1)
            .truncationMode(.tail)
            Spacer(minLength: 4)
            if showsOpen, let url = server.url {
                Link(destination: url) {
                    Image(systemName: "safari")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(style.primary)
                        .frame(width: 20, height: 20)
                        .background(Circle().fill(style.rowFill))
                }
                .accessibilityLabel("Open localhost:\(String(server.port)) in your browser")
            }
        }
        .padding(.horizontal, 7)
        .frame(height: 26)
        .background(RowBackground(style: style, highlighted: false))
    }
}

struct RowBackground: View {
    let style: ThemeStyle
    let highlighted: Bool

    var body: some View {
        RoundedRectangle(cornerRadius: style.rowRadius, style: .continuous)
            .fill(highlighted ? style.rowFill : style.rowFill.opacity(0.5))
            .overlay(
                RoundedRectangle(cornerRadius: style.rowRadius, style: .continuous)
                    .strokeBorder(style.rowStroke, lineWidth: 0.5)
            )
    }
}

/// A widget's title line: a symbol, a name and something on the right.
struct WidgetHeading<Trailing: View>: View {
    let title: String
    let symbol: String
    let style: ThemeStyle
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: symbol)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(style.accent)
                .widgetAccentable()
            Text(title)
                .font(.system(size: 11, weight: .semibold))
                .textCase(.uppercase)
                .foregroundStyle(style.secondary)
                .lineLimit(1)
            Spacer(minLength: 4)
            trailing
        }
    }
}

extension WidgetHeading where Trailing == EmptyView {
    init(title: String, symbol: String, style: ThemeStyle) {
        self.init(title: title, symbol: symbol, style: style) { EmptyView() }
    }
}

/// A little count, tinted when it means something waits on you.
struct CountBadge: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text)
            .font(.system(size: 10, weight: .bold).monospacedDigit())
            .foregroundStyle(color)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Capsule().fill(color.opacity(0.16)))
            .widgetAccentable()
    }
}

/// What a widget says when there's nothing to list, or no Visor to list it.
struct EmptyNote: View {
    let snapshot: WidgetSnapshot?
    let idle: String
    let style: ThemeStyle

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(headline)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(style.primary)
            Text(detail)
                .font(.system(size: 10))
                .foregroundStyle(style.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private var headline: String {
        guard let snapshot else { return "Open Visor" }
        return snapshot.appRunning ? idle : "Visor isn't running"
    }

    private var detail: String {
        guard let snapshot else { return "This fills in once Visor has started." }
        return snapshot.appRunning ? "They show up here as they start." : "Open Visor to see live work."
    }
}
