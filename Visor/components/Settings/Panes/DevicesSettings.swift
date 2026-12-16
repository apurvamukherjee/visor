import Defaults
import SwiftUI

struct DevicesSettings: View {
    @ObservedObject private var status = DeviceStatus.shared

    var body: some View {
        Form {
            Section {
                Defaults.Toggle(key: .shareDeviceStatus) {
                    Text("Share this Mac's status with my other Visor devices")
                }
                .settingAnchor("shareDeviceStatus")
            } footer: {
                Text(
                    "Shares this Mac's name, the app in front and the song it's playing. "
                        + "Anyone on the same Wi-Fi can read it, so leave this off on public networks."
                )
                    .foregroundStyle(.secondary)
            }
            Section("My devices") {
                if status.peers.isEmpty {
                    Text("No other devices are sharing. Turn this on in Visor on your other Mac or PC.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(status.peers) { peer in
                        PeerRow(peer: peer)
                    }
                }
            }
        }
        .formStyle(.grouped)
        .animation(.smooth, value: status.peers)
        .onAppear { status.watch() }
        .onDisappear { status.unwatch() }
    }
}

private struct PeerRow: View {
    let peer: DeviceStatus.Peer

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: peer.platform == "Windows" ? "pc" : "laptopcomputer")
                .font(.title2)
                .foregroundStyle(.secondary)
                .frame(width: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(peer.name).font(.headline)
                if !peer.app.isEmpty {
                    Text("Using \(peer.app)").font(.callout).foregroundStyle(.secondary)
                }
                if !peer.title.isEmpty {
                    Label(
                        peer.artist.isEmpty ? peer.title : "\(peer.title) · \(peer.artist)",
                        systemImage: peer.isPlaying ? "play.fill" : "pause.fill"
                    )
                    .font(.callout)
                    .foregroundStyle(.secondary)
                }
            }
            .lineLimit(1)
            .contentTransition(.opacity)
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}
