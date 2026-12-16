import Combine
import Foundation
import Network

/// What a Chromecast or Google Cast speaker is playing. macOS's Now Playing
/// never sees a cast: the sender hands playback to the device, so the device
/// itself is asked. Everything runs on the main queue; the traffic is tiny.
final class CastController: ObservableObject, MediaControllerProtocol {
    /// Not an app: a cast has no local app to show or open.
    static let bundleIdentifier = "cast.visor"

    @Published private(set) var playbackState = CastController.emptyState

    struct Session: Identifiable, Equatable {
        let id: NWEndpoint
        let name: String
        let title: String
        let artist: String
        let isPlaying: Bool
        let isCurrent: Bool
    }

    /// Every cast device on the network with media loaded, for the Playing On tab.
    @Published private(set) var sessions: [Session] = []
    /// The device the user picked in the Playing On tab; the notch's controls follow it.
    private var pinned: NWEndpoint?

    var playbackStatePublisher: AnyPublisher<PlaybackState, Never> {
        $playbackState.eraseToAnyPublisher()
    }

    var supportsVolumeControl: Bool { true }
    var supportsFavorite: Bool { false }
    /// What the receiver says it allows; a SEEK it doesn't support is ignored by it.
    var supportsSeeking: Bool { current?.media?.canSeek ?? false }

    private let browser = NWBrowser(for: .bonjourWithTXTRecord(type: "_googlecast._tcp", domain: nil), using: .tcp)
    private var devices: [NWEndpoint: CastDevice] = [:]
    /// Each device's name as set in Google Home: the "fn" key of its Bonjour TXT record.
    private var names: [NWEndpoint: String] = [:]
    private var artworkURL: URL?
    private var artwork: Data?

    private static var emptyState: PlaybackState {
        var state = PlaybackState(bundleIdentifier: bundleIdentifier)
        state.title = ""
        state.artist = ""
        state.album = ""
        return state
    }

    init() {
        browser.browseResultsChangedHandler = { [weak self] results, _ in
            guard let self else { return }
            for result in results {
                if case let .bonjour(txt) = result.metadata, let name = txt["fn"] { self.names[result.endpoint] = name }
            }
            self.reconcile(Set(results.map(\.endpoint)))
        }
        browser.start(queue: .main)
    }

    deinit {
        browser.cancel()
        devices.values.forEach { $0.close() }
    }

    func setFavorite(_ favorite: Bool) async {}
    func toggleShuffle() async {}
    func toggleRepeat() async {}

    /// Makes `endpoint` the device the notch shows and controls.
    func select(_ endpoint: NWEndpoint) {
        pinned = endpoint
        publish()
    }

    func togglePlay(on endpoint: NWEndpoint) {
        guard let device = devices[endpoint], let media = device.media else { return }
        device.sendMedia(media.isPlaying ? "PAUSE" : "PLAY")
    }

    func togglePlay() async {
        guard let device = current, let media = device.media else { return }
        device.sendMedia(media.isPlaying ? "PAUSE" : "PLAY")
    }

    func nextTrack() async {
        current?.sendMedia("QUEUE_UPDATE", ["jump": 1])
    }

    func previousTrack() async {
        current?.sendMedia("QUEUE_UPDATE", ["jump": -1])
    }

    func seek(to time: Double) async {
        current?.sendMedia("SEEK", ["currentTime": time])
    }

    func setVolume(_ level: Double) async {
        current?.setVolume(max(0, min(1, level)))
    }

    func isActive() -> Bool {
        current != nil
    }

    func updatePlaybackInfo() async {
        current?.requestStatus()
    }

    private func reconcile(_ endpoints: Set<NWEndpoint>) {
        for gone in Set(devices.keys).subtracting(endpoints) {
            devices.removeValue(forKey: gone)?.close()
            names[gone] = nil
            if pinned == gone { pinned = nil }
        }
        for endpoint in endpoints where devices[endpoint] == nil {
            connect(endpoint)
        }
        publish()
    }

    private func connect(_ endpoint: NWEndpoint) {
        let device = CastDevice(endpoint: endpoint)
        device.onChange = { [weak self] in self?.publish() }
        device.onFailure = { [weak self, weak device] in
            guard let self, let device, self.devices[endpoint] === device else { return }
            self.devices[endpoint] = nil
            self.publish()
            // A speaker that dropped off Wi-Fi briefly stays listed by Bonjour.
            DispatchQueue.main.asyncAfter(deadline: .now() + 10) { [weak self] in
                guard let self, self.devices[endpoint] == nil,
                      self.browser.browseResults.contains(where: { $0.endpoint == endpoint }) else { return }
                self.connect(endpoint)
            }
        }
        devices[endpoint] = device
        device.start()
    }

    /// The device that is playing, else the one whose media changed last.
    private var current: CastDevice? {
        if let pinned, let device = devices[pinned], device.media != nil { return device }
        return devices.values.filter { $0.media != nil }.max { a, b in
            guard let x = a.media, let y = b.media else { return false }
            if x.isPlaying != y.isPlaying { return y.isPlaying }
            return x.updated < y.updated
        }
    }

    private func publish() {
        let shown = current
        let list = devices.compactMap { endpoint, device -> Session? in
            guard let media = device.media else { return nil }
            return Session(
                id: endpoint, name: name(of: endpoint), title: media.title,
                artist: media.artist ?? device.appName, isPlaying: media.isPlaying, isCurrent: device === shown
            )
        }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        if list != sessions { sessions = list }
        guard let device = current, let media = device.media else {
            if playbackState != Self.emptyState { playbackState = Self.emptyState }
            return
        }
        var state = PlaybackState(bundleIdentifier: Self.bundleIdentifier)
        state.title = media.title
        state.artist = media.artist ?? device.appName
        state.album = media.album ?? ""
        state.duration = media.duration
        state.currentTime = media.currentTime
        state.lastUpdated = media.updated
        state.isPlaying = media.isPlaying
        state.playbackRate = media.isPlaying ? media.rate : 0
        state.volume = device.volume
        state.artwork = artwork(for: media.imageURL)
        playbackState = state
    }

    private func name(of endpoint: NWEndpoint) -> String {
        if let name = names[endpoint] { return name }
        if case let .service(name, _, _, _) = endpoint { return name }
        return "Cast device"
    }

    private func artwork(for url: URL?) -> Data? {
        guard url != artworkURL else { return artwork }
        artworkURL = url
        artwork = nil
        if let url {
            Task { @MainActor [weak self] in
                guard let (data, _) = try? await URLSession.shared.data(from: url),
                      let self, self.artworkURL == url else { return }
                self.artwork = data
                self.publish()
            }
        }
        return nil
    }
}

/// One Cast v2 connection: TLS to the device, a virtual connection to its
/// receiver, and one to the app playing media once there is one.
private final class CastDevice {
    struct Media {
        var sessionID: Int
        var title: String
        var artist: String?
        var album: String?
        var imageURL: URL?
        var duration: Double
        var currentTime: Double
        var rate: Double
        var isPlaying: Bool
        var canSeek: Bool
        var updated: Date
    }

    /// The SEEK bit of a receiver's supportedMediaCommands.
    private static let seekCommand = 2

    private enum Namespace {
        static let connection = "urn:x-cast:com.google.cast.tp.connection"
        static let heartbeat = "urn:x-cast:com.google.cast.tp.heartbeat"
        static let receiver = "urn:x-cast:com.google.cast.receiver"
        static let media = "urn:x-cast:com.google.cast.media"
    }

    private(set) var media: Media?
    private(set) var appName = ""
    private(set) var volume = 0.5
    var onChange: (() -> Void)?
    var onFailure: (() -> Void)?

    private let connection: NWConnection
    private var transportID: String?
    private var requestID = 0
    private var heartbeat: Timer?

    init(endpoint: NWEndpoint) {
        let tls = NWProtocolTLS.Options()
        // Cast devices present self-signed certificates; there is no CA to
        // check them against, and every Cast sender accepts them.
        sec_protocol_options_set_verify_block(tls.securityProtocolOptions, { _, _, complete in complete(true) }, .main)
        connection = NWConnection(to: endpoint, using: NWParameters(tls: tls))
    }

    func start() {
        connection.stateUpdateHandler = { [weak self] state in
            guard let self else { return }
            switch state {
            case .ready:
                self.send(Namespace.connection, to: "receiver-0", ["type": "CONNECT"])
                self.send(Namespace.receiver, to: "receiver-0", ["type": "GET_STATUS"])
                self.heartbeat = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in
                    self?.send(Namespace.heartbeat, to: "receiver-0", ["type": "PING"])
                }
                self.receive()
            case .failed:
                self.fail()
            default:
                break
            }
        }
        connection.start(queue: .main)
    }

    func close() {
        heartbeat?.invalidate()
        connection.stateUpdateHandler = nil
        connection.cancel()
    }

    func requestStatus() {
        send(Namespace.receiver, to: "receiver-0", ["type": "GET_STATUS"])
        if let transportID {
            send(Namespace.media, to: transportID, ["type": "GET_STATUS"])
        }
    }

    func sendMedia(_ type: String, _ extra: [String: Any] = [:]) {
        guard let transportID, let media else { return }
        let payload = extra.merging(["type": type, "mediaSessionId": media.sessionID]) { $1 }
        send(Namespace.media, to: transportID, payload)
    }

    func setVolume(_ level: Double) {
        send(Namespace.receiver, to: "receiver-0", ["type": "SET_VOLUME", "volume": ["level": level]])
    }

    private func fail() {
        close()
        onFailure?()
    }

    private func send(_ namespace: String, to destination: String, _ payload: [String: Any]) {
        requestID += 1
        var payload = payload
        payload["requestId"] = requestID
        guard let data = try? JSONSerialization.data(withJSONObject: payload),
              let json = String(bytes: data, encoding: .utf8) else {
            assertionFailure("Cast payload is not JSON: \(payload)")
            return
        }
        let frame = CastFrame(source: "sender-0", destination: destination, namespace: namespace, payload: json)
        connection.send(content: frame.encoded(), completion: .contentProcessed { [weak self] error in
            if error != nil { self?.fail() }
        })
    }

    private func receive() {
        connection.receive(minimumIncompleteLength: 4, maximumLength: 4) { [weak self] header, _, _, error in
            guard let self else { return }
            guard error == nil, let header, header.count == 4 else { return self.fail() }
            let length = header.reduce(0) { $0 << 8 | Int($1) }
            guard length > 0, length <= CastFrame.maxLength else { return self.fail() }
            self.connection.receive(minimumIncompleteLength: length, maximumLength: length) { [weak self] body, _, _, error in
                guard let self else { return }
                guard error == nil, let body, let frame = CastFrame(body: body) else { return self.fail() }
                self.handle(frame)
                self.receive()
            }
        }
    }

    private func handle(_ frame: CastFrame) {
        let data = Data(frame.payload.utf8)
        guard let type = (try? JSONDecoder().decode(CastHeader.self, from: data))?.type else { return }
        switch (frame.namespace, type) {
        case (Namespace.heartbeat, "PING"):
            send(Namespace.heartbeat, to: frame.source, ["type": "PONG"])
        case (Namespace.connection, "CLOSE") where frame.source == transportID:
            transportID = nil
            media = nil
            onChange?()
        case (Namespace.receiver, "RECEIVER_STATUS"):
            if let status = try? JSONDecoder().decode(ReceiverStatus.self, from: data) {
                apply(status.status)
            }
        case (Namespace.media, "MEDIA_STATUS") where frame.source == transportID:
            if let status = try? JSONDecoder().decode(MediaStatus.self, from: data) {
                apply(status.status.first)
            }
        default:
            break
        }
    }

    private func apply(_ status: ReceiverStatus.Status) {
        if let level = status.volume?.level { volume = level }
        let app = status.applications?.first { app in
            app.namespaces?.contains { $0.name == Namespace.media } == true
        }
        appName = app?.displayName ?? ""
        if app?.transportId != transportID {
            transportID = app?.transportId
            media = nil
            if let transportID {
                send(Namespace.connection, to: transportID, ["type": "CONNECT"])
                send(Namespace.media, to: transportID, ["type": "GET_STATUS"])
            }
        }
        onChange?()
    }

    private func apply(_ status: MediaStatus.Status?) {
        // IDLE is also the gap between queued tracks; MusicManager's
        // inactivity timeout keeps that from flashing the notch shut.
        guard let status, status.playerState != "IDLE" else {
            media = nil
            onChange?()
            return
        }
        // The receiver sends media info only when it changes.
        let previous = media?.sessionID == status.mediaSessionId ? media : nil
        let metadata = status.media?.metadata
        let isPlaying = status.playerState == "PLAYING" || status.playerState == "BUFFERING"
        media = Media(
            sessionID: status.mediaSessionId,
            title: metadata?.title ?? previous?.title ?? "",
            artist: metadata.map { $0.artist ?? $0.subtitle } ?? previous?.artist,
            album: metadata.map { $0.albumName } ?? previous?.album,
            imageURL: metadata.map { $0.images?.first.flatMap { URL(string: $0.url) } } ?? previous?.imageURL,
            duration: status.media?.duration ?? previous?.duration ?? 0,
            currentTime: status.currentTime ?? previous?.currentTime ?? 0,
            rate: status.playerState == "PLAYING" ? status.playbackRate ?? 1 : 0,
            isPlaying: isPlaying,
            canSeek: status.supportedMediaCommands.map { $0 & Self.seekCommand != 0 } ?? previous?.canSeek ?? true,
            updated: Date()
        )
        onChange?()
    }
}

private struct CastHeader: Decodable {
    let type: String?
}

private struct ReceiverStatus: Decodable {
    struct Status: Decodable {
        let applications: [CastApplication]?
        let volume: CastVolume?
    }
    let status: Status
}

private struct CastApplication: Decodable {
    struct Namespace: Decodable { let name: String }
    let displayName: String?
    let transportId: String?
    let namespaces: [Namespace]?
}

private struct CastVolume: Decodable {
    let level: Double?
}

private struct MediaStatus: Decodable {
    struct Status: Decodable {
        let mediaSessionId: Int
        let playerState: String
        let playbackRate: Double?
        let currentTime: Double?
        let supportedMediaCommands: Int?
        let media: CastMedia?
    }
    let status: [Status]
}

private struct CastMedia: Decodable {
    struct Metadata: Decodable {
        let title: String?
        let artist: String?
        let subtitle: String?
        let albumName: String?
        let images: [CastImage]?
    }
    let duration: Double?
    let metadata: Metadata?
}

private struct CastImage: Decodable {
    let url: String
}
