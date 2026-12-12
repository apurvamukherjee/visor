import Foundation

// Foundation only: the desktop widgets compile this file too, so the app and
// the widget extension read and write one shape.

/// What the desktop widgets show: the Dev tab's activity (builds and coding
/// agents) and the local servers, as the app last saw them.
///
/// The widget extension is sandboxed and can't run `lsof` or receive
/// `visor://` links, so the app writes this file and asks WidgetKit to reload
/// when something a widget shows has changed.
struct WidgetSnapshot: Codable, Equatable {
    struct Item: Codable, Equatable, Identifiable {
        enum Kind: String, Codable { case progress, agent }
        enum State: String, Codable { case running, waiting, done, failed }

        /// Unique per run, so a build that starts again is a new row.
        let id: String
        var kind: Kind
        /// "claude", "codex" or "generic" for an agent.
        var source: String?
        var title: String
        var message: String?
        var state: State
        /// A fraction for a progress ring, when the build sends one.
        var fraction: Double?
        var startedAt: Date
        var updatedAt: Date
        /// When the notch would drop it. Until then a running or waiting item is live.
        var expiresAt: Date
        /// Still in the notch when the snapshot was written, not only history.
        var isLive: Bool

        var agentName: String {
            switch source {
            case "claude": "Claude"
            case "codex": "Codex"
            default: title.isEmpty ? "Agent" : title
            }
        }

        /// Live at `date`: the notch still shows it.
        func isLive(at date: Date) -> Bool { isLive && expiresAt > date }

        var isFinished: Bool { state == .done || state == .failed }

        /// What a row draws, with the ring in tenths.
        fileprivate var look: [String] {
            [id, kind.rawValue, source ?? "", title, message ?? "", state.rawValue,
             fraction.map { String(Int(($0 * 10).rounded())) } ?? "", isLive ? "1" : "0"]
        }
    }

    struct Server: Codable, Equatable, Identifiable {
        let port: Int
        var process: String
        var folder: String?

        var id: Int { port }
        var url: URL? { URL(string: "http://localhost:\(port)") }
    }

    var writtenAt: Date
    /// False once Visor quits, so a widget doesn't show a stale "working".
    var appRunning: Bool
    /// Newest first: what's live now, then recent history.
    var items: [Item]
    var servers: [Server]
    /// When the server list was last read; nil while no widget asks for it.
    var serversReadAt: Date?

    static let empty = WidgetSnapshot(writtenAt: .distantPast, appRunning: false, items: [], servers: [], serversReadAt: nil)

    /// The same picture, ignoring what a widget doesn't draw (when each item
    /// last reported, small steps of a progress ring): an agent reports on
    /// every tool it uses, and WidgetKit rations how often widgets reload.
    func looksSame(as other: WidgetSnapshot) -> Bool {
        appRunning == other.appRunning && servers == other.servers && items.map(\.look) == other.items.map(\.look)
    }

    // MARK: - File

    static let fileName = "snapshot.json"

    /// ~/Library/Application Support/Visor/Widgets, from the real home folder.
    /// The widget runs in a sandbox whose home is its container, and its
    /// entitlements open this one folder of the real home to it, read only.
    static var folderURL: URL {
        let home: String
        if let entry = getpwuid(getuid()), let dir = entry.pointee.pw_dir {
            home = String(cString: dir)
        } else {
            home = NSHomeDirectory()
        }
        return URL(fileURLWithPath: home, isDirectory: true)
            .appendingPathComponent("Library/Application Support/Visor/Widgets", isDirectory: true)
    }

    static var fileURL: URL { folderURL.appendingPathComponent(fileName) }

    static func load() -> WidgetSnapshot? {
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        return try? decoder.decode(WidgetSnapshot.self, from: data)
    }

    /// Written whole, then moved into place, so a widget never reads half a file.
    func save() throws {
        let manager = FileManager.default
        try manager.createDirectory(at: Self.folderURL, withIntermediateDirectories: true,
                                    attributes: [.posixPermissions: 0o700])
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        let data = try encoder.encode(self)
        try data.write(to: Self.fileURL, options: [.atomic])
        try? manager.setAttributes([.posixPermissions: 0o600], ofItemAtPath: Self.fileURL.path)
    }
}

/// The widgets' kinds, shared so the app can reload just the ones that changed.
enum WidgetKinds {
    static let agents = "VisorAgentsWidget"
    static let dev = "VisorDevWidget"
    static let servers = "VisorServersWidget"

    /// The ones that show the server list, which costs a scan to keep fresh.
    static let showingServers: Set<String> = [dev, servers]
}
