import AppKit
import Defaults
import SwiftUI

/// A Claude Code permission prompt waiting in the notch.
struct CockpitPrompt: Identifiable, Equatable {
    let id: UUID
    let request: Cockpit.Request
    /// Why it needs a press and hold, or nil for a plain Allow.
    let risk: String?
    let arrivedAt: Date
    let deadline: Date

    var agentName: String { request.source == "codex" ? "Codex" : "Claude" }
    var symbol: String { ToolSummary.symbol(for: request.tool) }
    /// MCP tools read better without their mcp__server__ prefix.
    var toolName: String {
        guard request.tool.hasPrefix("mcp__") else { return request.tool }
        let parts = request.tool.split(separator: "_", omittingEmptySubsequences: true)
        return parts.count >= 3 ? "\(parts[1]) · \(parts.dropFirst(2).joined(separator: "_"))" : request.tool
    }
}

/// Answers Claude Code's permission prompts from the notch.
///
/// `visor agent claude`, run as Claude Code's PermissionRequest hook, sends the
/// prompt over a Unix socket and waits. A prompt shows as a card under the
/// notch until it's allowed, denied, handed back to the terminal, or the wait
/// runs out (then the hook prints nothing and Claude Code asks as it always has).
@MainActor
final class AgentCockpit: ObservableObject {
    static let shared = AgentCockpit()

    /// Oldest first: the front card is the one that has waited longest.
    @Published private(set) var prompts: [CockpitPrompt] = []
    /// A press of ⌘↩ on a card that needs a hold, so the card can say so.
    @Published private(set) var holdHint: UUID?

    private var connections: [UUID: CockpitConnection] = [:]
    private let server = CockpitServer()
    private var expiryTask: Task<Void, Never>?
    private var hintTask: Task<Void, Never>?
    private weak var focusedPanel: SkyLightWindow?
    private var keyMonitor: Any?

    private init() {
        server.onRequest = { [weak self] request, connection in self?.receive(request, on: connection) }
        server.onHangUp = { [weak self] connection in self?.hungUp(connection) }
    }

    var front: CockpitPrompt? { prompts.first }
    var isPending: Bool { !prompts.isEmpty }

    func isWaiting(session: String) -> Bool {
        prompts.contains { $0.request.session == session }
    }

    /// Listens while the cockpit is on in Settings.
    func start() {
        Task { [weak self] in
            for await enabled in Defaults.updates(.agentCockpit) {
                guard let self else { return }
                if enabled { self.server.start() } else { self.server.stop() }
                if !enabled { self.passAll() }
            }
        }
    }

    // MARK: - Answers

    func allow(_ prompt: CockpitPrompt) { answer(prompt, .allow) }
    func deny(_ prompt: CockpitPrompt) { answer(prompt, .deny) }

    /// Hands the prompt back to Claude Code's own, and brings its terminal forward.
    func answerInTerminal(_ prompt: CockpitPrompt) {
        answer(prompt, .pass)
        if let bundleID = prompt.request.app,
           let app = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first {
            app.activate()
        }
    }

    /// Brings a card from behind to the front.
    func bringForward(_ prompt: CockpitPrompt) {
        guard let index = prompts.firstIndex(where: { $0.id == prompt.id }), index > 0 else { return }
        withAnimation(.spring(response: 0.36, dampingFraction: 0.82)) {
            prompts.insert(prompts.remove(at: index), at: 0)
        }
    }

    /// A turn that ended or a session that closed has nothing left to ask.
    func sessionEnded(_ session: String) {
        for prompt in prompts where prompt.request.session == session { answer(prompt, .pass, quietly: true) }
    }

    private func answer(_ prompt: CockpitPrompt, _ decision: Cockpit.Decision, quietly: Bool = false) {
        guard prompts.contains(where: { $0.id == prompt.id }) else { return }
        if let line = UnixSocket.line(Cockpit.Answer(decision: decision)) {
            connections[prompt.id]?.send(line)
        }
        connections[prompt.id] = nil
        withAnimation(.spring(response: 0.36, dampingFraction: 0.82)) {
            prompts.removeAll { $0.id == prompt.id }
        }
        if !quietly && decision != .pass {
            NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now)
        }
        // Allowed or denied, Claude carries on; passed, it now asks in the terminal.
        if decision != .pass && !isWaiting(session: prompt.request.session) {
            ActivityCenter.shared.agent(id: prompt.request.session, source: prompt.request.source, event: .working,
                                        project: prompt.request.project, message: nil, app: prompt.request.app)
        }
        if prompts.isEmpty { setKeyboardFocus(false, window: nil) }
        scheduleExpiry()
    }

    private func passAll() {
        for prompt in prompts { answer(prompt, .pass, quietly: true) }
    }

    // MARK: - Requests

    private func receive(_ request: Cockpit.Request, on connection: CockpitConnection) {
        guard Defaults[.agentCockpit], Cockpit.handles(tool: request.tool) else {
            if let line = UnixSocket.line(Cockpit.Answer(decision: .pass)) { connection.send(line) }
            return
        }
        let wait = TimeInterval(min(max(Defaults[.cockpitWait], 10), Int(Cockpit.maxWait)))
        let prompt = CockpitPrompt(id: connection.id, request: request, risk: CommandRisk.reason(tool: request.tool, summary: request.summary),
                                   arrivedAt: .now, deadline: .now.addingTimeInterval(wait))
        connections[prompt.id] = connection
        withAnimation(.spring(response: 0.42, dampingFraction: 0.8)) { prompts.append(prompt) }
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
        ActivityCenter.shared.agent(id: request.session, source: request.source, event: .waiting, project: request.project,
                                    message: "\(request.tool): \(ToolSummary.clip(request.summary, 100))", app: request.app,
                                    announce: false)
        scheduleExpiry()
    }

    /// The hook went away: Claude Code timed it out, or the prompt was answered in the terminal.
    private func hungUp(_ connection: CockpitConnection) {
        guard connections[connection.id] != nil else { return }
        connections[connection.id] = nil
        withAnimation(.smooth) { prompts.removeAll { $0.id == connection.id } }
        if prompts.isEmpty { setKeyboardFocus(false, window: nil) }
        scheduleExpiry()
    }

    private func scheduleExpiry() {
        expiryTask?.cancel()
        guard let next = prompts.map(\.deadline).min() else { return }
        expiryTask = Task { [weak self] in
            guard (try? await Task.sleep(for: .seconds(max(0, next.timeIntervalSinceNow)), tolerance: .seconds(0.3))) != nil,
                  let self else { return }
            let now = Date()
            for prompt in self.prompts where prompt.deadline <= now { self.answer(prompt, .pass, quietly: true) }
            self.scheduleExpiry()
        }
    }

    // MARK: - Keyboard

    /// While the pointer is over a card, the notch takes the keyboard so ⌘↩
    /// allows and ⎋ denies. The panel never activates, so your app stays in front.
    func setKeyboardFocus(_ focus: Bool, window: NSWindow?) {
        // Quick capture's field keeps the keyboard while it's up.
        if focus, !QuickCapture.shared.isActive, let panel = window as? SkyLightWindow, isPending {
            focusedPanel = panel
            panel.acceptsKeyboard = true
            panel.makeKey()
            installKeyMonitor()
        } else if !focus {
            removeKeyMonitor()
            if let panel = focusedPanel, !QuickCapture.shared.isActive {
                panel.acceptsKeyboard = false
                panel.resignKey()
            }
            focusedPanel = nil
        }
    }

    private func installKeyMonitor() {
        guard keyMonitor == nil else { return }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            let handled = MainActor.assumeIsolated { self.handleKey(event) }
            return handled ? nil : event
        }
    }

    private func removeKeyMonitor() {
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        keyMonitor = nil
    }

    /// True when the key was the cockpit's.
    private func handleKey(_ event: NSEvent) -> Bool {
        guard let front, event.window === focusedPanel else { return false }
        let modifiers = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        switch event.keyCode {
        case 36, 76: // Return, keypad Enter
            guard modifiers == .command else { return false }
            if front.risk != nil {
                flashHoldHint(front)
            } else {
                allow(front)
            }
            return true
        case 53: // Escape
            deny(front)
            return true
        default:
            return false
        }
    }

    private func flashHoldHint(_ prompt: CockpitPrompt) {
        NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .now)
        withAnimation(.smooth) { holdHint = prompt.id }
        hintTask?.cancel()
        hintTask = Task { [weak self] in
            guard (try? await Task.sleep(for: .seconds(1.6))) != nil else { return }
            withAnimation(.smooth) { self?.holdHint = nil }
        }
    }
}

// MARK: - Socket

/// One hook waiting on an answer. Only its reading thread closes it, so a late
/// answer can't land on a file descriptor that has since been reused.
final class CockpitConnection: @unchecked Sendable {
    let id = UUID()
    private let fd: Int32
    private let lock = NSLock()
    private var isOpen = true

    init(fd: Int32) {
        self.fd = fd
    }

    func readRequest() -> Cockpit.Request? {
        UnixSocket.setReadTimeout(fd, seconds: 5)
        guard let line = UnixSocket.readLine(fd, limit: Cockpit.maxLine) else { return nil }
        UnixSocket.setReadTimeout(fd, seconds: 0)
        return try? JSONDecoder().decode(Cockpit.Request.self, from: line)
    }

    /// Writes the answer and ends the conversation, which wakes `waitForHangUp`.
    func send(_ data: Data) {
        lock.lock()
        defer { lock.unlock() }
        guard isOpen else { return }
        UnixSocket.writeAll(fd, data)
        shutdown(fd, SHUT_RDWR)
    }

    /// Blocks until the hook closes its end, or the answer is sent.
    func waitForHangUp() {
        var byte: UInt8 = 0
        while true {
            let count = read(fd, &byte, 1)
            if count < 0 && errno == EINTR { continue }
            if count <= 0 { return }
        }
    }

    func close() {
        lock.lock()
        defer { lock.unlock() }
        guard isOpen else { return }
        isOpen = false
        Darwin.close(fd)
    }
}

/// Listens on Cockpit.socketPath() for the `visor` tool, and only for this user.
final class CockpitServer: @unchecked Sendable {
    /// Both run on the main actor.
    var onRequest: (@MainActor (Cockpit.Request, CockpitConnection) -> Void)?
    var onHangUp: (@MainActor (CockpitConnection) -> Void)?

    private let queue = DispatchQueue(label: "com.apurvamukherjee.visor.cockpit")
    private var source: DispatchSourceRead?

    func start() {
        queue.async { [self] in
            guard source == nil else { return }
            let path = Cockpit.socketPath()
            let folder = (path as NSString).deletingLastPathComponent
            try? FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
            chmod(folder, 0o700)
            unlink(path)
            guard var address = UnixSocket.address(path) else { return }
            let fd = socket(AF_UNIX, SOCK_STREAM, 0)
            guard fd >= 0 else { return }
            let bound = withUnsafePointer(to: &address) { pointer in
                pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(fd, $0, UnixSocket.addressLength) }
            }
            guard bound == 0, listen(fd, 16) == 0 else {
                Darwin.close(fd)
                return
            }
            chmod(path, 0o600)
            _ = fcntl(fd, F_SETFL, fcntl(fd, F_GETFL) | O_NONBLOCK)
            let source = DispatchSource.makeReadSource(fileDescriptor: fd, queue: queue)
            source.setEventHandler { [weak self] in self?.acceptAll(fd) }
            // The file stays; a hook that finds no one listening falls back to the terminal.
            source.setCancelHandler { Darwin.close(fd) }
            source.resume()
            self.source = source
        }
    }

    func stop() {
        queue.async { [self] in
            source?.cancel()
            source = nil
        }
    }

    private func acceptAll(_ listener: Int32) {
        while true {
            let client = accept(listener, nil, nil)
            guard client >= 0 else { return }
            // BSD sockets inherit non-blocking from the listener; reads here block.
            _ = fcntl(client, F_SETFL, fcntl(client, F_GETFL) & ~O_NONBLOCK)
            var uid: uid_t = 0
            var gid: gid_t = 0
            guard getpeereid(client, &uid, &gid) == 0, uid == getuid() else {
                Darwin.close(client)
                continue
            }
            UnixSocket.ignoreSigPipe(client)
            let connection = CockpitConnection(fd: client)
            // One thread per waiting prompt: there are only ever a few.
            DispatchQueue.global(qos: .userInitiated).async { [weak self] in self?.serve(connection) }
        }
    }

    private func serve(_ connection: CockpitConnection) {
        guard let request = connection.readRequest() else {
            connection.close()
            return
        }
        // Main-queue order keeps the hang-up after the request it ends.
        DispatchQueue.main.async { [weak self] in
            MainActor.assumeIsolated { self?.onRequest?(request, connection) }
        }
        connection.waitForHangUp()
        DispatchQueue.main.async { [weak self] in
            MainActor.assumeIsolated { self?.onHangUp?(connection) }
        }
        connection.close()
    }
}
