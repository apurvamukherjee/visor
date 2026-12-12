import Defaults
import SwiftUI

/// The Dev tab: builds and agents on the left, local servers on the right.
struct DevView: View {
    @ObservedObject private var activities = ActivityCenter.shared
    @ObservedObject private var scanner = PortScanner.shared

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            column("Activity", systemImage: "sparkles") {
                if activities.recent.isEmpty {
                    emptyActivity
                } else {
                    ForEach(activities.recent.prefix(12), id: \.rowID) { ActivityRow(activity: $0) }
                }
            }
            Divider().overlay(Color.white.opacity(0.08))
            column("Servers", systemImage: "server.rack") {
                if scanner.ports.isEmpty {
                    placeholder("Nothing is listening on localhost.")
                } else {
                    ForEach(scanner.ports) { PortRow(port: $0, stopping: scanner.stopping.contains($0.pid)) }
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 4)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        // Ports are read only while the tab is on screen.
        .task {
            while !Task.isCancelled {
                await scanner.scan()
                try? await Task.sleep(for: .seconds(5), tolerance: .seconds(1))
            }
        }
    }

    private func column<Content: View>(_ title: LocalizedStringKey, systemImage: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(title, systemImage: systemImage)
                .font(.system(.subheadline, weight: .semibold))
                .foregroundStyle(.gray)
                .textCase(.uppercase)
            OverflowScroll(content: content)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func placeholder(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .font(.callout)
            .foregroundStyle(.gray)
            .padding(.top, 6)
    }

    private var emptyActivity: some View {
        VStack(alignment: .leading, spacing: 8) {
            placeholder("Builds and coding agents show up here.")
            Button {
                SettingsWindowController.shared.showWindow(pane: SettingsTab.developer.slug)
            } label: {
                Label("Connect Claude Code or Codex", systemImage: "link")
                    .font(.system(.callout, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .frame(height: 26)
                    .background(Capsule().fill(Color.effectiveAccent))
            }
            .buttonStyle(PlainButtonStyle())
        }
    }
}

/// Scrolls only when its rows overflow, so swiping up over a list that fits
/// still closes the notch. Not a ViewThatFits: measuring the scroll view as a
/// candidate on every open stalled the expand animation by 100 ms or more.
private struct OverflowScroll<Content: View>: View {
    @EnvironmentObject private var vm: VisorViewModel
    @ViewBuilder let content: Content
    @State private var contentHeight: CGFloat = 0
    @State private var visibleHeight: CGFloat = 0

    private var overflows: Bool { contentHeight > visibleHeight + 0.5 }

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 2) { content }
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { visibleHeight = $0 }
        .scrollDisabled(!overflows)
        .onHover { vm.isOverScrollingList = $0 && overflows }
        .onDisappear { vm.isOverScrollingList = false }
    }
}

private extension Activity {
    /// A run of the same id is a new row each time it starts.
    var rowID: String { "\(id)@\(startedAt.timeIntervalSince1970)" }
}

private struct ActivityRow: View {
    let activity: Activity
    @State private var hovering = false

    var body: some View {
        Button {
            ActivityCenter.shared.focus(activity)
        } label: {
            HStack(spacing: 8) {
                ActivityGlyph(activity: activity, size: 11)
                    .frame(width: 16, height: 16)
                VStack(alignment: .leading, spacing: 0) {
                    Text(activity.kind == .agent ? "\(activity.agentName) · \(activity.title)" : activity.title)
                        .font(.system(.callout, weight: .medium))
                        .foregroundStyle(.white)
                    if let message = activity.message {
                        Text(message)
                            .font(.system(.caption))
                            .foregroundStyle(.gray)
                    }
                }
                .lineLimit(1)
                .truncationMode(.middle)
                Spacer(minLength: 4)
                if !activity.trail.isEmpty {
                    ToolTrail(steps: activity.trail.suffix(6))
                }
                Text(activity.updatedAt, style: .relative)
                    .font(.system(.caption).monospacedDigit())
                    .foregroundStyle(.gray)
                    .lineLimit(1)
                    .fixedSize()
            }
            .padding(.horizontal, 6)
            .frame(height: 30)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(.white.opacity(hovering ? 0.08 : 0)))
            .contentShape(Rectangle())
        }
        .buttonStyle(PlainButtonStyle())
        .onHover { hovering = $0 }
        .help(activity.appBundleID == nil ? ActivityGlyph.label(activity) : "Show in its terminal")
        .contextMenu {
            Button("Dismiss") { ActivityCenter.shared.dismiss(activity.id) }
        }
    }
}

/// The last tools an agent used, oldest faintest, newest on the right.
private struct ToolTrail: View {
    let steps: ArraySlice<ToolStep>

    var body: some View {
        HStack(spacing: 4) {
            ForEach(Array(steps.enumerated()), id: \.element.id) { index, step in
                Image(systemName: step.symbol)
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(fade(index)))
                    .help(Self.tip(step))
                    .transition(.push(from: .trailing))
            }
        }
        .animation(.snappy(duration: 0.3), value: steps.last?.id)
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
    }

    private var label: String {
        let names = steps.map { $0.tool }
        return "Recent tools: " + names.joined(separator: ", ")
    }

    private static func tip(_ step: ToolStep) -> String {
        guard let line = step.line else { return step.tool }
        return "\(step.tool): \(line)"
    }

    private func fade(_ index: Int) -> Double {
        let position = Double(index + 1) / Double(max(steps.count, 1))
        return 0.35 + 0.65 * position
    }
}

private struct PortRow: View {
    let port: ListeningPort
    let stopping: Bool
    @State private var copied = false

    var body: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(stopping ? Color.orange : Color.green)
                .frame(width: 6, height: 6)
            Text(":\(String(port.port))")
                .font(.system(.callout, weight: .semibold).monospacedDigit())
                .foregroundStyle(.white)
            HStack(spacing: 3) {
                if let folder = port.folder {
                    Text(folder).foregroundStyle(.white.opacity(0.75))
                        .truncationMode(.tail)
                    Text("·")
                }
                Text(port.process).fixedSize()
            }
            .font(.system(.subheadline))
            .foregroundStyle(.gray)
            .lineLimit(1)
            Spacer(minLength: 4)
            rowButton(copied ? "checkmark" : "doc.on.doc", label: "Copy URL") {
                guard let url = port.url else { return }
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(url.absoluteString, forType: .string)
                withAnimation(.smooth) { copied = true }
                Task {
                    try? await Task.sleep(for: .seconds(1.2))
                    withAnimation(.smooth) { copied = false }
                }
            }
            rowButton("safari", label: "Open in browser") {
                if let url = port.url { NSWorkspace.shared.open(url) }
            }
            HoldToStopButton(disabled: stopping) { PortScanner.shared.stop(port) }
        }
        .padding(.horizontal, 6)
        .frame(height: 30)
    }

    private func rowButton(_ systemImage: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(.subheadline, weight: .semibold))
                .foregroundStyle(.white)
                .contentTransition(.symbolEffect(.replace))
                .frame(width: 24, height: 24)
                .background(Circle().fill(Color(nsColor: .secondarySystemFill)))
        }
        .buttonStyle(PlainButtonStyle())
        .help(label)
        .accessibilityLabel(label)
    }
}

/// Stops a server only after a 0.8 s press, while a ring fills, so a stray
/// click can't take down something you're working on.
private struct HoldToStopButton: View {
    let disabled: Bool
    let action: () -> Void
    @State private var progress: CGFloat = 0
    private static let hold = 0.8

    var body: some View {
        ZStack {
            Circle().fill(Color(nsColor: .secondarySystemFill))
            Circle()
                .trim(from: 0, to: progress)
                .stroke(Color.red, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Image(systemName: "stop.fill")
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(progress > 0 ? .red : .white)
        }
        .frame(width: 24, height: 24)
        .opacity(disabled ? 0.4 : 1)
        .contentShape(Circle())
        .onLongPressGesture(minimumDuration: Self.hold) {
            guard !disabled else { return }
            NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now)
            action()
            progress = 0
        } onPressingChanged: { pressing in
            guard !disabled else { return }
            withAnimation(pressing ? .linear(duration: Self.hold) : .smooth) { progress = pressing ? 1 : 0 }
        }
        .help("Hold to stop")
        .accessibilityLabel("Stop server")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { if !disabled { action() } }
    }
}
