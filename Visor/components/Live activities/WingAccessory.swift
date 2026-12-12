import SwiftUI

/// What the closed notch's trailing wing shows in place of the visualizer:
/// a running timer, the bell when it ends, a download in progress, or a build
/// or coding agent reporting through `visor`.
enum WingAccessory: Equatable {
    case meeting
    case activity(Activity)
    /// A task's deadline is near or just passed.
    case task(Date)
    case download(Double)
    case timer(ClosedRange<Date>)
    case bell

    /// The timer's digits need more room than the square wing gives the
    /// visualizer; both wings widen together so the island stays centred.
    static let textWingWidth: CGFloat = 44

    var needsTextWidth: Bool {
        switch self {
        case .timer, .meeting, .task: true
        case .download, .bell, .activity: false
        }
    }

    /// Stands in for the album cover when nothing is playing.
    var leadingSymbol: String {
        switch self {
        case .meeting: "video.fill"
        case .task: "checklist"
        case .download: "arrow.down"
        case .timer, .bell: "timer"
        case .activity(let activity): activity.kind == .agent ? "sparkles" : "hammer.fill"
        }
    }
}

/// The leading wing: the app an agent runs in when it's known, else the symbol.
struct WingAccessoryLeading: View {
    let accessory: WingAccessory

    var body: some View {
        if case .activity(let activity) = accessory, let icon = activity.appBundleID.flatMap(Self.icon) {
            Image(nsImage: icon)
                .resizable()
                .interpolation(.high)
                .frame(width: 16, height: 16)
                .accessibilityLabel(activity.agentName)
        } else {
            Image(systemName: accessory.leadingSymbol)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white)
        }
    }

    private static func icon(_ bundleID: String) -> NSImage? {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID).map { NSWorkspace.shared.icon(forFile: $0.path) }
    }
}

/// A build or agent's state in a glyph: busy dots, a ring, a raised hand when
/// it needs you, then a tick or a cross. Every effect is drawn by the system.
struct ActivityGlyph: View {
    let activity: Activity
    var size: CGFloat = 12
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            switch activity.state {
            case .running(let fraction?):
                WingRing(fraction: fraction)
            case .running(nil):
                if let step = activity.trail.last {
                    // The tools an agent uses tick past, newest pushing up from below.
                    ZStack {
                        Image(systemName: step.symbol)
                            .foregroundStyle(.white)
                            .id(step.id)
                            .transition(reduceMotion ? .opacity : .push(from: .bottom))
                    }
                    .clipped()
                    .animation(.snappy(duration: 0.3), value: step.id)
                } else {
                    Image(systemName: "ellipsis")
                        .foregroundStyle(.white)
                        .symbolEffect(.variableColor.iterative.dimInactiveLayers, options: .repeating, isActive: !reduceMotion)
                }
            case .waiting:
                Image(systemName: "hand.raised.fill")
                    .foregroundStyle(.orange)
                    .symbolEffect(.pulse, options: .repeating, isActive: !reduceMotion)
            case .done:
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                    .symbolEffect(.bounce, value: activity.updatedAt)
            case .failed:
                Image(systemName: "xmark.octagon.fill")
                    .foregroundStyle(.red)
                    .symbolEffect(.bounce, value: activity.updatedAt)
            }
        }
        .font(.system(size: size, weight: .semibold))
        .accessibilityLabel(Self.label(activity))
    }

    static func label(_ activity: Activity) -> String {
        let state = switch activity.state {
        case .running(let fraction?): "\(Int(fraction * 100)) percent"
        case .running(nil): activity.trail.last.map { "working, last used \($0.tool)" } ?? "working"
        case .waiting: "needs you"
        case .done: "done"
        case .failed: "failed"
        }
        return "\(activity.kind == .agent ? activity.agentName + ", " : "")\(activity.title), \(state)"
    }
}

/// The ring a download or a `visor progress` fills.
struct WingRing: View {
    let fraction: Double

    var body: some View {
        ZStack {
            Circle().stroke(.white.opacity(0.2), lineWidth: 2.5)
            Circle()
                .trim(from: 0, to: fraction)
                .stroke(Color.effectiveAccent, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.smooth, value: fraction)
        }
        .padding(3)
    }
}

struct WingAccessoryView: View {
    let accessory: WingAccessory

    var body: some View {
        switch accessory {
        case .meeting:
            // A button inside the closed notch takes the click before the
            // notch's own tap-to-open does.
            Button {
                MeetingMonitor.shared.join()
            } label: {
                Text("Join")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(Color.effectiveAccent))
            }
            .buttonStyle(PlainButtonStyle())
        case .task(let deadline):
            Group {
                if deadline > Date() {
                    Text(timerInterval: Date()...deadline, countsDown: true)
                } else {
                    Text("Due")
                }
            }
            .font(.system(size: 12, weight: .semibold).monospacedDigit())
            .foregroundStyle(deadline > Date() ? Color.orange : Color.red)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
        case .timer(let range):
            Text(timerInterval: range, countsDown: true)
                .font(.system(size: 12, weight: .semibold).monospacedDigit())
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        case .bell:
            Image(systemName: "bell.fill")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Color.effectiveAccent)
                .symbolEffect(.pulse)
        case .download(let fraction):
            WingRing(fraction: fraction)
        case .activity(let activity):
            ActivityWing(activity: activity)
        }
    }
}

/// The trailing wing for a build or agent. A click brings its terminal
/// forward; a button here takes the click before the notch's tap-to-open.
private struct ActivityWing: View {
    let activity: Activity
    @ObservedObject private var center = ActivityCenter.shared

    var body: some View {
        Button {
            center.focus(activity)
        } label: {
            ActivityGlyph(activity: activity)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
                .overlay(alignment: .topTrailing) {
                    if center.agentCount > 1 {
                        Text("\(center.agentCount)")
                            .font(.system(size: 8, weight: .bold).monospacedDigit())
                            .foregroundStyle(.black)
                            .padding(.horizontal, 3)
                            .background(Capsule().fill(.white))
                            .offset(x: 4, y: -2)
                            .accessibilityLabel("\(center.agentCount) agents")
                    }
                }
        }
        .buttonStyle(PlainButtonStyle())
        .help(ActivityGlyph.label(activity))
        .contextMenu {
            Button("Dismiss") { center.dismiss(activity.id) }
            Button("Open Dev Tab") { CommandCenter.shared.run(.open(tab: .dev)) }
        }
    }
}
