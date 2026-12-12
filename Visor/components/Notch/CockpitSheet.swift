import AppKit
import SwiftUI

/// The agent cockpit's sheet: the prompt that has waited longest on a dark
/// glass card, the others stacked under it like notifications. Hovering fans
/// the stack out, and gives the notch the keyboard: ⌘↩ allows, ⎋ denies.
struct CockpitSheet: View {
    var width: CGFloat = 440
    @ObservedObject private var cockpit = AgentCockpit.shared
    @State private var hovering = false
    @State private var window: NSWindow?

    private static let spring = Animation.spring(response: 0.34, dampingFraction: 0.8)
    private static let fanLimit = 2

    private var others: [CockpitPrompt] { Array(cockpit.prompts.dropFirst()) }

    var body: some View {
        if let front = cockpit.front {
            VStack(spacing: 0) {
                CockpitCard(prompt: front, waiting: cockpit.prompts.count, compact: hovering && !others.isEmpty)
                    .id(front.id)
                    .transition(.asymmetric(insertion: .move(edge: .bottom).combined(with: .opacity), removal: .opacity))
                if hovering {
                    VStack(spacing: 3) {
                        ForEach(others.prefix(Self.fanLimit)) { CockpitRow(prompt: $0) }
                    }
                    .padding(.top, 3)
                    .transition(.move(edge: .top).combined(with: .opacity))
                } else {
                    stackedEdges
                }
            }
            .frame(width: width)
            .background(WindowReader(window: $window))
            .onHover { inside in
                withAnimation(Self.spring) { hovering = inside }
                cockpit.setKeyboardFocus(inside, window: window)
            }
            .onDisappear { cockpit.setKeyboardFocus(false, window: nil) }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(cockpit.prompts.count == 1 ? "Claude Code asks permission" : "\(cockpit.prompts.count) permission prompts")
        }
    }

    /// The cards behind the front one, peeking out under it.
    @ViewBuilder
    private var stackedEdges: some View {
        ForEach(Array(others.prefix(Self.fanLimit).enumerated()), id: \.element.id) { index, prompt in
            UnevenRoundedRectangle(bottomLeadingRadius: 8, bottomTrailingRadius: 8, style: .continuous)
                .fill(.white.opacity(index == 0 ? 0.11 : 0.06))
                .overlay(alignment: .bottom) {
                    if prompt.risk != nil { Rectangle().fill(.red.opacity(0.6)).frame(height: 1) }
                }
                .frame(height: 4)
                .padding(.horizontal, CGFloat(index + 1) * 12)
                .transition(.opacity)
        }
    }
}

/// One prompt: who asks, the tool, what it will run, and the answers.
struct CockpitCard: View {
    let prompt: CockpitPrompt
    /// How many prompts wait in all, this one included.
    var waiting = 1
    /// One line of command while the stack is fanned out, to leave room.
    var compact = false
    @ObservedObject private var cockpit = AgentCockpit.shared

    private var risky: Bool { prompt.risk != nil }
    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 14, style: .continuous) }

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            header
            command
            footer
        }
        .padding(.horizontal, 10)
        .padding(.top, 9)
        .padding(.bottom, 8)
        .background {
            shape.fill(LinearGradient(colors: [.white.opacity(0.11), .white.opacity(0.05)], startPoint: .top, endPoint: .bottom))
        }
        .overlay {
            shape.strokeBorder(risky ? Color.red.opacity(0.85) : .white.opacity(0.12), lineWidth: risky ? 1.2 : 0.5)
        }
        .shadow(color: risky ? .red.opacity(0.35) : .clear, radius: 10)
        .overlay(alignment: .bottom) { countdown }
    }

    private var header: some View {
        HStack(spacing: 6) {
            AgentAppIcon(bundleID: prompt.request.app)
            Text("\(prompt.agentName) · \(prompt.request.project)")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer(minLength: 6)
            if waiting > 1 {
                Text("1 of \(waiting)")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.gray)
                    .fixedSize()
            }
            Label(prompt.toolName, systemImage: prompt.symbol)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(risky ? .red : .white.opacity(0.75))
                .lineLimit(1)
                .padding(.horizontal, 7)
                .frame(height: 18)
                .background(Capsule().fill(risky ? Color.red.opacity(0.16) : .white.opacity(0.08)))
        }
    }

    private var command: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(prompt.request.summary)
                .font(.system(size: 12, weight: .regular, design: .monospaced))
                .foregroundStyle(.white)
                .lineLimit(compact ? 1 : 2)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)
                .textSelection(.enabled)
            if !compact, let detail = prompt.request.detail {
                Text(detail.split(separator: "\n", omittingEmptySubsequences: true).first.map(String.init) ?? detail)
                    .font(.system(size: 10, design: prompt.request.tool == "Bash" ? .default : .monospaced))
                    .foregroundStyle(.gray)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(.black.opacity(0.55)))
        .help(prompt.request.summary)
    }

    private var footer: some View {
        HStack(spacing: 6) {
            if cockpit.holdHint == prompt.id {
                Label("Press and hold Allow", systemImage: "hand.tap.fill")
                    .foregroundStyle(.orange)
                    .transition(.opacity)
            } else if let risk = prompt.risk {
                Label(risk, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.red)
            }
            Spacer(minLength: 6)
            Button {
                cockpit.answerInTerminal(prompt)
            } label: {
                Text("Terminal")
                    .foregroundStyle(.gray)
                    .padding(.horizontal, 6)
                    .frame(height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PlainButtonStyle())
            .help("Answer in the terminal instead")
            CockpitButton(title: "Deny", key: "⎋", fill: .white.opacity(0.14), tint: .white) { cockpit.deny(prompt) }
                .help("Deny (Escape)")
            if risky {
                HoldToAllowButton { cockpit.allow(prompt) }
            } else {
                CockpitButton(title: "Allow", key: "⌘↩", fill: Color.effectiveAccent, tint: .white) { cockpit.allow(prompt) }
                    .help("Allow (Command-Return)")
            }
        }
        .font(.system(size: 11, weight: .semibold))
        .lineLimit(1)
    }

    /// The time left before Claude Code asks in the terminal instead.
    private var countdown: some View {
        ProgressView(timerInterval: prompt.arrivedAt ... prompt.deadline, countsDown: true) {
            EmptyView()
        } currentValueLabel: {
            EmptyView()
        }
        .progressViewStyle(.linear)
        .tint(.white.opacity(0.35))
        .controlSize(.mini)
        .frame(height: 2)
        .padding(.horizontal, 14)
        .padding(.bottom, 1)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// A waiting prompt in the fanned-out stack; a click brings it to the front.
private struct CockpitRow: View {
    let prompt: CockpitPrompt
    @State private var hovering = false

    var body: some View {
        Button {
            AgentCockpit.shared.bringForward(prompt)
        } label: {
            HStack(spacing: 7) {
                Image(systemName: prompt.symbol)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(prompt.risk == nil ? .white.opacity(0.7) : .red)
                    .frame(width: 14)
                Text(prompt.request.project)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white)
                    .fixedSize()
                Text(prompt.request.summary)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.gray)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 9)
            .frame(height: 20)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(.white.opacity(hovering ? 0.12 : 0.06)))
            .overlay {
                if prompt.risk != nil {
                    RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(.red.opacity(0.5), lineWidth: 0.5)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PlainButtonStyle())
        .onHover { hovering = $0 }
        .help("Show this one")
    }
}

private struct CockpitButton: View {
    let title: LocalizedStringKey
    let key: String
    let fill: Color
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Text(title)
                Text(key)
                    .font(.system(size: 10, weight: .medium))
                    .opacity(0.6)
            }
            .foregroundStyle(tint)
            .padding(.horizontal, 10)
            .frame(height: 24)
            .background(Capsule().fill(fill))
            .contentShape(Capsule())
        }
        .buttonStyle(PlainButtonStyle())
    }
}

/// Allow for a risky command: a press and hold while the capsule fills, the
/// same gesture the Dev tab asks for before it stops a server.
private struct HoldToAllowButton: View {
    let action: () -> Void
    @State private var progress: CGFloat = 0
    private static let hold = 1.0

    var body: some View {
        Text("Hold to allow")
            .foregroundStyle(.white)
            .padding(.horizontal, 12)
            .frame(height: 24)
            .background {
                GeometryReader { geometry in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.red.opacity(0.28))
                        Capsule().fill(Color.red).frame(width: geometry.size.width * progress)
                    }
                }
                .clipShape(Capsule())
            }
            .contentShape(Capsule())
            .onLongPressGesture(minimumDuration: Self.hold) {
                NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now)
                progress = 0
                action()
            } onPressingChanged: { pressing in
                withAnimation(pressing ? .linear(duration: Self.hold) : .smooth) { progress = pressing ? 1 : 0 }
            }
            .help("Press and hold to allow")
            .accessibilityLabel("Allow")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { action() }
    }
}

/// The terminal or editor the agent runs in, or sparkles when it's unknown.
private struct AgentAppIcon: View {
    let bundleID: String?

    var body: some View {
        if let icon = bundleID.flatMap(Self.icon) {
            Image(nsImage: icon)
                .resizable()
                .interpolation(.high)
                .frame(width: 15, height: 15)
        } else {
            Image(systemName: "sparkles")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.orange)
                .frame(width: 15, height: 15)
        }
    }

    private static func icon(_ bundleID: String) -> NSImage? {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID).map { NSWorkspace.shared.icon(forFile: $0.path) }
    }
}

/// Hands back the window a view sits in, so the cockpit can give it the keyboard.
private struct WindowReader: NSViewRepresentable {
    @Binding var window: NSWindow?

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async { window = view.window }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        if nsView.window !== window {
            DispatchQueue.main.async { window = nsView.window }
        }
    }
}
