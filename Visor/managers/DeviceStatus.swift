import AppKit
import Combine
import Defaults
import Foundation
import Network

/// Opt-in status sharing between devices running Visor. Each one that shares
/// announces its own name, front app and track in its Bonjour TXT record; the
/// others read it. No connection carries data: incoming ones are refused.
final class DeviceStatus: ObservableObject {
    static let shared = DeviceStatus()

    struct Peer: Identifiable, Equatable {
        let id: String
        let name: String
        let platform: String
        let app: String
        let title: String
        let artist: String
        let isPlaying: Bool
    }

    @Published private(set) var peers: [Peer] = []

    private static let type = "_visor-status._tcp"
    /// Tells this Mac's own announcement apart from the other devices'.
    private static let ownID = UUID().uuidString
    /// A TXT value is at most 255 bytes; titles are cut well before that.
    private static let maxValue = 120

    private var listener: NWListener?
    private var browser: NWBrowser?
    private var watchers = 0
    private var cancellables = Set<AnyCancellable>()
    private var frontApp = NSWorkspace.shared.frontmostApplication?.localizedName ?? ""
    private var lastTXT: [String: String] = [:]

    private init() {}

    func start() {
        Defaults.publisher(.shareDeviceStatus)
            .map(\.newValue)
            .removeDuplicates()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] sharing in sharing ? self?.advertise() : self?.stopAdvertising() }
            .store(in: &cancellables)
        NSWorkspace.shared.notificationCenter
            .publisher(for: NSWorkspace.didActivateApplicationNotification)
            .compactMap { ($0.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?.localizedName }
            .sink { [weak self] name in
                self?.frontApp = name
                self?.updateTXT()
            }
            .store(in: &cancellables)
        MusicManager.shared.$localState
            .debounce(for: .seconds(1), scheduler: DispatchQueue.main)
            .sink { [weak self] _ in self?.updateTXT() }
            .store(in: &cancellables)
    }

    /// Lists the other sharing devices while the Devices pane is open.
    func watch() {
        watchers += 1
        guard watchers == 1 else { return }
        let browser = NWBrowser(for: .bonjourWithTXTRecord(type: Self.type, domain: nil), using: .tcp)
        browser.browseResultsChangedHandler = { [weak self] results, _ in
            guard let self else { return }
            let list = results.compactMap { Self.peer($0, ownID: Self.ownID) }
                .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
            if list != self.peers { self.peers = list }
        }
        browser.start(queue: .main)
        self.browser = browser
    }

    func unwatch() {
        watchers = max(0, watchers - 1)
        guard watchers == 0 else { return }
        browser?.cancel()
        browser = nil
        peers = []
    }

    private func advertise() {
        guard listener == nil else { return }
        do {
            let listener = try NWListener(using: .tcp)
            listener.newConnectionHandler = { $0.cancel() }
            listener.stateUpdateHandler = { [weak self] state in
                if case let .failed(error) = state {
                    NSLog("Device status listener failed: \(error)")
                    self?.stopAdvertising()
                }
            }
            listener.service = service(txt: currentTXT())
            listener.start(queue: .main)
            self.listener = listener
        } catch {
            NSLog("Device status listener could not start: \(error)")
        }
    }

    private func stopAdvertising() {
        listener?.cancel()
        listener = nil
        lastTXT = [:]
    }

    private func updateTXT() {
        guard let listener else { return }
        let txt = currentTXT()
        guard txt != lastTXT else { return }
        listener.service = service(txt: txt)
    }

    private func service(txt: [String: String]) -> NWListener.Service {
        lastTXT = txt
        return NWListener.Service(name: Host.current().localizedName, type: Self.type, txtRecord: NWTXTRecord(txt))
    }

    private func currentTXT() -> [String: String] {
        let local = MusicManager.shared.localState
        let hasTrack = !(local?.title.isEmpty ?? true)
        return [
            "id": Self.ownID,
            "os": "macOS",
            "app": String(frontApp.prefix(Self.maxValue)),
            "title": hasTrack ? String((local?.title ?? "").prefix(Self.maxValue)) : "",
            "artist": hasTrack ? String((local?.artist ?? "").prefix(Self.maxValue)) : "",
            "playing": hasTrack && local?.isPlaying == true ? "1" : "0",
        ]
    }

    static func peer(_ result: NWBrowser.Result, ownID: String) -> Peer? {
        guard case let .service(name, _, _, _) = result.endpoint,
              case let .bonjour(txt) = result.metadata,
              let id = txt["id"], id != ownID else { return nil }
        return Peer(
            id: id, name: name, platform: txt["os"] ?? "", app: txt["app"] ?? "",
            title: txt["title"] ?? "", artist: txt["artist"] ?? "", isPlaying: txt["playing"] == "1"
        )
    }
}
