import Combine
import Foundation
import Network

/// Speakers, TVs, lights and other smart devices on the Wi-Fi, found the way
/// they announce themselves (Bonjour). Browsing runs only while the Playing On tab is open.
final class NetworkDevices: ObservableObject {
    static let shared = NetworkDevices()

    enum Kind: String {
        case speaker, television, light, plug, bridge, printer, other

        var icon: String {
            switch self {
            case .speaker: "hifispeaker.fill"
            case .television: "tv.fill"
            case .light: "lightbulb.fill"
            case .plug: "poweroutlet.type.b.fill"
            case .bridge: "point.3.connected.trianglepath.dotted"
            case .printer: "printer.fill"
            case .other: "dot.radiowaves.left.and.right"
            }
        }
    }

    struct Device: Identifiable, Equatable {
        var id: String { name }
        let name: String
        let kind: Kind
        /// What announced it: "AirPlay", "Google Cast", "HomeKit"…
        let via: String
    }

    @Published private(set) var devices: [Device] = []

    /// Each entry must also be listed under NSBonjourServices in project.yml, or macOS hides it.
    private struct Service {
        let type: String
        let via: String
        let kind: Kind
    }

    private static let services: [Service] = [
        Service(type: "_googlecast._tcp", via: "Google Cast", kind: .speaker),
        Service(type: "_airplay._tcp", via: "AirPlay", kind: .speaker),
        Service(type: "_raop._tcp", via: "AirPlay", kind: .speaker),
        Service(type: "_spotify-connect._tcp", via: "Spotify Connect", kind: .speaker),
        Service(type: "_sonos._tcp", via: "Sonos", kind: .speaker),
        Service(type: "_hap._tcp", via: "HomeKit", kind: .other),
        Service(type: "_hue._tcp", via: "Philips Hue", kind: .bridge),
        Service(type: "_elg._tcp", via: "Elgato", kind: .light),
        Service(type: "_ipp._tcp", via: "Printer", kind: .printer),
    ]

    private var browsers: [NWBrowser] = []
    private var found: [String: [NWBrowser.Result]] = [:]
    private var users = 0

    func start() {
        users += 1
        guard users == 1 else { return }
        browsers = Self.services.map { service in
            let browser = NWBrowser(for: .bonjourWithTXTRecord(type: service.type, domain: nil), using: .tcp)
            browser.browseResultsChangedHandler = { [weak self] results, _ in
                self?.found[service.type] = Array(results)
                self?.publish()
            }
            browser.start(queue: .main)
            return browser
        }
    }

    func stop() {
        users = max(0, users - 1)
        guard users == 0 else { return }
        browsers.forEach { $0.cancel() }
        browsers = []
        found = [:]
    }

    private func publish() {
        var byName: [String: Device] = [:]
        // A HomePod is announced by AirPlay and RAOP alike; one row per name, earliest service wins.
        for service in Self.services {
            for result in found[service.type] ?? [] {
                guard let device = Self.device(result, via: service.via, kind: service.kind),
                      byName[device.name.lowercased()] == nil else { continue }
                byName[device.name.lowercased()] = device
            }
        }
        let list = byName.values.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        if list != devices { devices = list }
    }

    static func device(_ result: NWBrowser.Result, via: String, kind: Kind) -> Device? {
        guard case let .service(service, type, _, _) = result.endpoint else { return nil }
        var txt: NWTXTRecord?
        if case let .bonjour(record) = result.metadata { txt = record }
        // Cast's friendly name is in "fn"; RAOP prefixes the name with the device's MAC address.
        var name = txt?["fn"] ?? service
        if type.hasPrefix("_raop"), let mark = name.firstIndex(of: "@") { name = String(name[name.index(after: mark)...]) }
        var kind = kind
        if let model = txt?["md"]?.lowercased() ?? txt?["model"]?.lowercased(),
           model.contains("tv") || model.contains("appletv") { kind = .television }
        if type.hasPrefix("_hap"), let category = txt?["ci"].flatMap(Int.init) { kind = homeKitKind(category) }
        return Device(name: name, kind: kind, via: via)
    }

    /// HomeKit Accessory Protocol category numbers.
    static func homeKitKind(_ category: Int) -> Kind {
        switch category {
        case 5: .light
        case 7, 8: .plug
        case 2: .bridge
        case 31, 36: .television
        case 26: .speaker
        default: .other
        }
    }
}
