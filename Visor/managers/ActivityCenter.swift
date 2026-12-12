import AppKit
import SwiftUI

/// Something running outside Visor that the notch keeps an eye on: a build
/// sent with `visor progress` or `visor run`, or a coding agent's session.
struct Activity: Identifiable, Equatable {
    enum Kind: Equatable { case progress, agent }
    enum State: Equatable {
        /// A fraction for a progress ring, or nil for "busy".
        case running(Double?)
        /// An agent waiting on you: a permission or a question.
        case waiting
        case done
        case failed
    }

    let id: String
    var kind: Kind
    var title: String
    var message: String?
    /// "claude", "codex" or "generic" for an agent.
    var source: String?
    /// The app it runs in (the terminal or editor), focused on a click.
    var appBundleID: String?
    var state: State
    let startedAt: Date
    var updatedAt: Date
    /// The tools an agent used, oldest first, for the notch's trail.
    var trail: [ToolStep] = []

    var isFinished: Bool { state == .done || state == .failed }

    /// When it leaves the notch on its own. A finished one lingers long enough
    /// to be noticed; one that stops reporting is dropped after a while.
    var expiresAt: Date {
        switch state {
        case .done, .failed: updatedAt.addingTimeInterval(8)
        case .waiting: updatedAt.addingTimeInterval(2 * 60 * 60)
        case .running: updatedAt.addingTimeInterval(kind == .agent ? 2 * 60 * 60 : 10 * 60)
        }
    }

    var agentName: String {
        switch source {
        case "claude": "Claude"
        case "codex": "Codex"
        default: title
        }
    }
}

/// One tool call an agent made, as the trail shows it.
struct ToolStep: Identifiable, Equatable {
    let id: Int
    let tool: String
    /// "npm test", "ContentView.swift".
    let line: String?
    let time: Date

    var symbol: String { ToolSummary.symbol(for: tool) }
}

/// A one-off line from `visor notify`, shown for a moment in the notch.
struct Banner: Equatable {
    let title: String
    let subtitle: String?
    let symbol: String
    let style: VisorCommand.Style
    /// An agent waiting on you, tinted apart from a plain message.
    var attention = false
    let shownAt: Date
}

/// What the closed notch shows from outside Visor, and the Dev tab's list.
///
/// No ticking: one sleep runs until the earliest activity expires.
@MainActor
final class ActivityCenter: ObservableObject {
    static let shared = ActivityCenter()

    @Published private(set) var live: [Activity] = []
    /// Finished and current activities, newest first, for the Dev tab.
    @Published private(set) var recent: [Activity] = []
    @Published private(set) var banner: Banner?

    private static let recentLimit = 20
    private static let trailLimit = 12
    private var stepCounter = 0
    private static let bannerDuration: Duration = .seconds(4)
    /// The same banner sent again within this long is dropped.
    private static let bannerRepeat: TimeInterval = 2

    private var expiryTask: Task<Void, Never>?
    private var bannerTask: Task<Void, Never>?

    private init() {}

    /// The one the closed notch shows: something waiting on you first, then
    /// a fresh result, then whatever is still running, newest first.
    var top: Activity? {
        func rank(_ activity: Activity) -> Int {
            switch activity.state {
            case .waiting: 0
            case .failed, .done: 1
            case .running: 2
            }
        }
        return live.min { lhs, rhs in
            rank(lhs) != rank(rhs) ? rank(lhs) < rank(rhs) : lhs.updatedAt > rhs.updatedAt
        }
    }

    /// Agents with a session open, for the badge when there's more than one.
    var agentCount: Int { live.filter { $0.kind == .agent }.count }

    // MARK: - Updates

    func progress(id: String, progress: VisorCommand.Progress, title: String?) {
        let state: Activity.State = switch progress {
        case .busy: .running(nil)
        case let .value(value): .running(value)
        case .done: .done
        case .failed: .failed
        }
        upsert(Activity(id: "progress:" + id, kind: .progress, title: title ?? "", state: state, startedAt: .now, updatedAt: .now))
    }

    /// `announce` false skips the "needs you" banner, for a prompt the cockpit already shows.
    func agent(id: String, source: String, event: VisorCommand.AgentEvent, project: String?, message: String?, app: String?,
               tool: String? = nil, announce: Bool = true) {
        let key = "agent:" + id
        let state: Activity.State
        switch event {
        case .end:
            AgentCockpit.shared.sessionEnded(id)
            remove(key)
            return
        case .working: state = .running(nil)
        case .waiting: state = .waiting
        case .done, .failed:
            // A turn that ended has no prompt left to answer.
            AgentCockpit.shared.sessionEnded(id)
            state = event == .done ? .done : .failed
        }
        // The cockpit's card is the one place to answer; a later "needs you" from
        // the Notification hook is the same prompt, not a new one.
        let cockpitShowing = AgentCockpit.shared.isWaiting(session: id)
        let wasWaiting = live.first { $0.id == key }?.state == .waiting
        var trail: [ToolStep] = []
        if let tool {
            stepCounter += 1
            trail = [ToolStep(id: stepCounter, tool: tool, line: message, time: .now)]
        }
        upsert(Activity(id: key, kind: .agent, title: project ?? "", message: message, source: source, appBundleID: app,
                        state: cockpitShowing && state != .waiting ? .waiting : state, startedAt: .now, updatedAt: .now, trail: trail))
        if announce && !cockpitShowing && state == .waiting && !wasWaiting, let activity = live.first(where: { $0.id == key }) {
            NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
            show(Banner(title: "\(activity.agentName) needs you", subtitle: activity.title, symbol: "hand.raised.fill",
                        style: .info, attention: true, shownAt: Date()))
        }
    }

    func notify(title: String, subtitle: String?, symbol: String?, style: VisorCommand.Style, sound: Bool) {
        if let banner, banner.title == title, Date().timeIntervalSince(banner.shownAt) < Self.bannerRepeat { return }
        let fallback = switch style {
        case .info: "bell.fill"
        case .success: "checkmark.circle.fill"
        case .error: "xmark.octagon.fill"
        }
        let symbol = symbol.flatMap { NSImage(systemSymbolName: $0, accessibilityDescription: nil) == nil ? nil : $0 } ?? fallback
        show(Banner(title: title, subtitle: subtitle, symbol: symbol, style: style, shownAt: Date()))
        if sound { NSSound(named: style == .error ? "Basso" : "Glass")?.play() }
    }

    private func show(_ banner: Banner) {
        withAnimation(.smooth) { self.banner = banner }
        bannerTask?.cancel()
        bannerTask = Task { [weak self] in
            guard (try? await Task.sleep(for: Self.bannerDuration)) != nil else { return }
            withAnimation(.smooth) { self?.banner = nil }
        }
    }

    func dismiss(_ id: String) {
        remove(id)
    }

    /// Brings forward the terminal or editor the activity came from.
    func focus(_ activity: Activity) {
        guard let bundleID = activity.appBundleID,
              let app = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first else { return }
        app.activate()
    }

    // MARK: - Store

    /// Adds the activity, or updates the one with its id. An empty title or a
    /// nil field in `update` keeps what was there.
    private func upsert(_ update: Activity) {
        let now = Date()
        let finished = update.state == .done || update.state == .failed
        var activity: Activity
        if let index = live.firstIndex(where: { $0.id == update.id }) {
            activity = live[index]
            // A finished build that reports again is a new run.
            if activity.isFinished && !finished {
                activity = Activity(id: update.id, kind: update.kind, title: activity.title, state: update.state, startedAt: now, updatedAt: now)
            }
            if !update.title.isEmpty { activity.title = update.title }
            activity.source = update.source ?? activity.source
            activity.appBundleID = update.appBundleID ?? activity.appBundleID
            activity.message = update.message ?? (update.state == activity.state ? activity.message : nil)
            activity.state = update.state
            activity.updatedAt = now
            activity.trail.append(contentsOf: update.trail)
            if activity.trail.count > Self.trailLimit { activity.trail.removeFirst(activity.trail.count - Self.trailLimit) }
            live[index] = activity
        } else {
            activity = update
            if activity.title.isEmpty {
                activity.title = update.kind == .agent ? (update.source.map { $0 == "generic" ? "Agent" : $0.capitalized } ?? "Agent") : "Working"
            }
            live.append(activity)
        }
        recent.removeAll { $0.id == activity.id && $0.startedAt == activity.startedAt }
        recent.insert(activity, at: 0)
        if recent.count > Self.recentLimit { recent.removeLast(recent.count - Self.recentLimit) }
        scheduleExpiry()
    }

    private func remove(_ id: String) {
        live.removeAll { $0.id == id }
        scheduleExpiry()
    }

    private func scheduleExpiry() {
        expiryTask?.cancel()
        guard let next = live.map(\.expiresAt).min() else { return }
        expiryTask = Task { [weak self] in
            let wait = max(0, next.timeIntervalSinceNow)
            guard (try? await Task.sleep(for: .seconds(wait), tolerance: .seconds(0.5))) != nil, let self else { return }
            let now = Date()
            self.live.removeAll { $0.expiresAt <= now }
            self.scheduleExpiry()
        }
    }
}
