import AppKit
import Combine
import WidgetKit

/// Keeps the desktop widgets in step with the Dev tab.
///
/// The widgets can't see Visor's memory, so this writes a small snapshot file
/// and asks WidgetKit to reload, only when something a widget draws changed,
/// and no more than once every couple of seconds: WidgetKit rations reloads,
/// and the widgets count time on their own between them.
///
/// Servers are read with `lsof`, which the Dev tab does only while it's on
/// screen. While a widget that lists them is on the desktop, they're read here
/// every 30 seconds too, and never while the display sleeps.
@MainActor
final class WidgetBridge {
    static let shared = WidgetBridge()

    private static let debounce: DispatchQueue.SchedulerTimeType.Stride = .seconds(2)
    private static let serverInterval: Duration = .seconds(30)
    /// How often to look again for which widgets are on the desktop.
    private static let configurationInterval: Duration = .seconds(10 * 60)
    private static let historyLimit = 12
    private static let rewriteAfter: TimeInterval = 10 * 60

    private var cancellables: Set<AnyCancellable> = []
    private var lastWritten: WidgetSnapshot?
    private var serversWanted = false
    private var serversReadAt: Date?
    private var serverTask: Task<Void, Never>?
    private var configurationTask: Task<Void, Never>?
    private var displayAsleep = false

    private init() {}

    func start() {
        guard cancellables.isEmpty else { return }
        let activities = ActivityCenter.shared
        let scanner = PortScanner.shared
        Publishers.CombineLatest3(activities.$live, activities.$recent, scanner.$ports)
            .debounce(for: Self.debounce, scheduler: DispatchQueue.main)
            .sink { [weak self] live, recent, ports in
                MainActor.assumeIsolated { self?.write(live: live, recent: recent, ports: ports) }
            }
            .store(in: &cancellables)

        let workspace = NSWorkspace.shared.notificationCenter
        workspace.publisher(for: NSWorkspace.screensDidSleepNotification)
            .sink { [weak self] _ in MainActor.assumeIsolated { self?.displayAsleep = true } }
            .store(in: &cancellables)
        workspace.publisher(for: NSWorkspace.screensDidWakeNotification)
            .sink { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.displayAsleep = false
                    self?.refreshConfigurations()
                }
            }
            .store(in: &cancellables)

        configurationTask = Task { [weak self] in
            while !Task.isCancelled {
                self?.refreshConfigurations()
                try? await Task.sleep(for: Self.configurationInterval, tolerance: .seconds(60))
            }
        }
    }

    /// The widgets stop showing anything as running once Visor is gone.
    func stop() {
        serverTask?.cancel()
        configurationTask?.cancel()
        var snapshot = lastWritten ?? .empty
        snapshot.appRunning = false
        snapshot.writtenAt = .now
        snapshot.items = snapshot.items.map { item in
            var item = item
            item.isLive = false
            return item
        }
        try? snapshot.save()
        WidgetCenter.shared.reloadAllTimelines()
    }

    // MARK: - Snapshot

    private func write(live: [Activity], recent: [Activity], ports: [ListeningPort]) {
        var items: [WidgetSnapshot.Item] = []
        var seen: Set<String> = []
        // Live ones first, in the order the notch ranks them, then history.
        for activity in live.sorted(by: { $0.updatedAt > $1.updatedAt }) + recent {
            let isLive = live.contains { $0.id == activity.id && $0.startedAt == activity.startedAt }
            let item = Self.item(activity, live: isLive)
            guard seen.insert(item.id).inserted else { continue }
            items.append(item)
            if items.count >= Self.historyLimit { break }
        }
        let servers = ports.map { WidgetSnapshot.Server(port: $0.port, process: $0.process, folder: $0.folder) }
        let snapshot = WidgetSnapshot(writtenAt: .now, appRunning: true, items: items, servers: servers, serversReadAt: serversReadAt)
        // Nothing new to draw: skip the write and the reload, but refresh the
        // file now and then so the expiry times in it stay true.
        if let lastWritten, lastWritten.looksSame(as: snapshot),
           Date().timeIntervalSince(lastWritten.writtenAt) < Self.rewriteAfter { return }

        do {
            try snapshot.save()
        } catch {
            return
        }
        let previous = lastWritten
        lastWritten = snapshot
        reload(from: previous, to: snapshot)
    }

    /// Reloads only the kinds whose part of the snapshot changed.
    private func reload(from previous: WidgetSnapshot?, to snapshot: WidgetSnapshot) {
        guard let previous, previous.appRunning == snapshot.appRunning else {
            WidgetCenter.shared.reloadAllTimelines()
            return
        }
        let center = WidgetCenter.shared
        func agents(_ shot: WidgetSnapshot) -> WidgetSnapshot {
            var shot = shot
            shot.items = shot.items.filter { $0.kind == .agent }
            shot.servers = []
            return shot
        }
        let serversChanged = previous.servers != snapshot.servers
        if !agents(previous).looksSame(as: agents(snapshot)) { center.reloadTimelines(ofKind: WidgetKinds.agents) }
        if serversChanged || !previous.looksSame(as: snapshot) { center.reloadTimelines(ofKind: WidgetKinds.dev) }
        if serversChanged { center.reloadTimelines(ofKind: WidgetKinds.servers) }
    }

    private static func item(_ activity: Activity, live: Bool) -> WidgetSnapshot.Item {
        let state: WidgetSnapshot.Item.State
        var fraction: Double?
        switch activity.state {
        case let .running(value):
            state = .running
            fraction = value
        case .waiting: state = .waiting
        case .done: state = .done
        case .failed: state = .failed
        }
        return WidgetSnapshot.Item(
            id: "\(activity.id)@\(Int(activity.startedAt.timeIntervalSince1970))",
            kind: activity.kind == .agent ? .agent : .progress,
            source: activity.source,
            title: activity.title,
            message: activity.message,
            state: state,
            fraction: fraction,
            startedAt: activity.startedAt,
            updatedAt: activity.updatedAt,
            expiresAt: activity.expiresAt,
            isLive: live
        )
    }

    // MARK: - Servers

    /// Looks at which widgets are on the desktop and scans servers only if one lists them.
    private func refreshConfigurations() {
        WidgetCenter.shared.getCurrentConfigurations { [weak self] result in
            let kinds = (try? result.get())?.map(\.kind) ?? []
            let wanted = kinds.contains { WidgetKinds.showingServers.contains($0) }
            Task { @MainActor in self?.setServersWanted(wanted) }
        }
    }

    private func setServersWanted(_ wanted: Bool) {
        guard wanted != serversWanted || (wanted && serverTask == nil) else { return }
        serversWanted = wanted
        serverTask?.cancel()
        serverTask = nil
        guard wanted else { return }
        serverTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                if !self.displayAsleep {
                    await PortScanner.shared.scan()
                    self.serversReadAt = .now
                }
                try? await Task.sleep(for: Self.serverInterval, tolerance: .seconds(10))
            }
        }
    }
}
