import AppKit
import Defaults

/// Runs a VisorCommand, wherever it came from: a `visor://` link, the `visor`
/// tool, a Shortcuts action or an agent hook.
@MainActor
final class CommandCenter {
    static let shared = CommandCenter()

    /// Opens the notch on the display in use; set by the app delegate, which owns the windows.
    var openNotch: (() -> Void)?

    private init() {}

    func handle(_ url: URL) {
        guard let command = VisorCommand(url: url) else { return }
        run(command)
    }

    // swiftlint:disable:next cyclomatic_complexity
    func run(_ command: VisorCommand) {
        switch command {
        case let .notify(title, subtitle, symbol, style, sound):
            ActivityCenter.shared.notify(title: title, subtitle: subtitle, symbol: symbol, style: style, sound: sound)
        case let .progress(id, progress, title):
            ActivityCenter.shared.progress(id: id, progress: progress, title: title)
        case let .agent(id, source, event, project, message, app, tool):
            ActivityCenter.shared.agent(id: id, source: source, event: event, project: project, message: message, app: app, tool: tool)
        case let .timer(minutes):
            if let minutes { TimerManager.shared.start(minutes: minutes) } else { TimerManager.shared.cancel() }
        case let .addTask(text):
            addTask(text)
        case let .open(tab):
            VisorViewCoordinator.shared.currentView = switch tab {
            case .home: .home
            case .shelf: .shelf
            case .dev: Defaults[.devTab] ? .dev : .home
            case .cast: Defaults[.castPlayback] ? .cast : .home
            }
            openNotch?()
        case .peek:
            VisorViewCoordinator.shared.toggleSneakPeek(status: true, type: .music, duration: 3)
        case .joinMeeting:
            if MeetingMonitor.shared.active != nil {
                MeetingMonitor.shared.join()
            } else if let next = CalendarManager.shared.nextMeeting(grace: 5 * 60)?.meetingURL {
                NSWorkspace.shared.open(next)
            }
        case let .settings(pane, anchor):
            SettingsWindowController.shared.showWindow(pane: pane, anchor: anchor)
        }
    }

    /// Typed the way the quick-add bar reads it: "call bank tomorrow 5pm !!".
    @discardableResult
    func addTask(_ text: String, notes: String? = nil) -> TodoItem? {
        let entry = QuickEntry.parse(text)
        guard !entry.title.isEmpty else { return nil }
        var item = TodoItem(title: entry.title, deadline: entry.deadline)
        if let raw = entry.priority, let priority = TodoPriority(rawValue: raw) { item.priority = priority }
        item.notes = notes
        Defaults[.todos].append(item)
        return item
    }
}
