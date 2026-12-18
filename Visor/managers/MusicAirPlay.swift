import AppKit
import Combine

/// AirPlay speakers as the Music app sees them, so the Playing On tab can play
/// to one and set its volume. Music can only steer what Music itself sends: a
/// speaker another device is streaming to is out of reach this way.
@MainActor
final class MusicAirPlay: ObservableObject {
    static let shared = MusicAirPlay()

    struct Speaker: Equatable {
        let name: String
        let isSelected: Bool
        /// 0...1, as the notch's sliders use.
        let volume: Double
    }

    /// Keyed by lowercased name, as NetworkDevices matches names.
    @Published private(set) var speakers: [String: Speaker] = [:]
    @Published private(set) var isPlaying = false

    func speaker(named name: String) -> Speaker? {
        speakers[name.lowercased()]
    }

    func refresh() async {
        // Asking Music anything launches it; only talk to it when it's already open.
        guard !NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.Music").isEmpty else {
            speakers = [:]
            isPlaying = false
            return
        }
        let script = """
        tell application "Music"
            set out to (player state is playing) as text
            repeat with d in (every AirPlay device whose available is true and kind is not computer)
                set out to out & linefeed & (name of d) & tab & ((selected of d) as text) & tab & ((sound volume of d) as text)
            end repeat
            return out
        end tell
        """
        do {
            let lines = (try await AppleScriptHelper.execute(script)?.stringValue ?? "").components(separatedBy: "\n")
            isPlaying = lines.first == "true"
            var found: [String: Speaker] = [:]
            for line in lines.dropFirst() {
                let parts = line.components(separatedBy: "\t")
                guard parts.count == 3, let volume = Double(parts[2]) else { continue }
                found[parts[0].lowercased()] = Speaker(name: parts[0], isSelected: parts[1] == "true", volume: volume / 100)
            }
            speakers = found
        } catch {
            print("❌ Reading Music's AirPlay speakers failed: \(error)")
            speakers = [:]
        }
    }

    /// Pauses Music if it's playing to `speaker`; otherwise moves Music's output to it and plays.
    func togglePlay(_ speaker: Speaker) async {
        let device = "AirPlay device \(Self.quoted(speaker.name))"
        await run(speaker.isSelected && isPlaying
            ? "tell application \"Music\" to pause"
            : "tell application \"Music\"\nset current AirPlay devices to {\(device)}\nplay\nend tell")
    }

    func setVolume(_ level: Double, on speaker: Speaker) async {
        let percent = Int((max(0, min(1, level)) * 100).rounded())
        await run("tell application \"Music\" to set sound volume of AirPlay device \(Self.quoted(speaker.name)) to \(percent)")
    }

    private func run(_ script: String) async {
        do {
            try await AppleScriptHelper.execute(script)
        } catch {
            print("❌ Music AirPlay command failed: \(error)")
        }
        await refresh()
    }

    /// Device names come off the network, so they're escaped before they go into a script.
    nonisolated static func quoted(_ text: String) -> String {
        "\"" + text.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\""
    }
}
