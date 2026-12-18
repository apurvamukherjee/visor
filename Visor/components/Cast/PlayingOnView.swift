import SwiftUI

/// What the Mac and every Cast device on the network are playing, by name.
/// Tapping a row hands the notch's player (seek, skip, volume) to it.
struct PlayingOnView: View {
    @ObservedObject var cast: CastController
    @ObservedObject private var music = MusicManager.shared
    @ObservedObject private var network = NetworkDevices.shared
    @ObservedObject private var airPlay = MusicAirPlay.shared
    @EnvironmentObject private var vm: VisorViewModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var selection

    private struct Row: Identifiable {
        let id: String
        let icon: String
        let name: String
        let title: String
        let artist: String
        let isPlaying: Bool
        let isCurrent: Bool
        let toggle: () -> Void
        let select: () -> Void
    }

    private var rows: [Row] {
        var rows: [Row] = []
        if let mac = music.localState, !mac.title.isEmpty {
            rows.append(Row(
                id: "mac", icon: "laptopcomputer", name: Host.current().localizedName ?? "This Mac",
                title: mac.title, artist: mac.artist, isPlaying: mac.isPlaying, isCurrent: music.isMacShown,
                toggle: music.toggleMacPlay, select: music.selectMac
            ))
        }
        for session in cast.sessions {
            rows.append(Row(
                id: session.id.debugDescription, icon: "hifispeaker.fill", name: session.name,
                title: session.title, artist: session.artist, isPlaying: session.isPlaying,
                isCurrent: !music.isMacShown && session.isCurrent,
                toggle: { cast.togglePlay(on: session.id) }, select: { music.selectCast(session.id) }
            ))
        }
        return rows
    }

    var body: some View {
        let rows = rows
        ScrollView {
            LazyVStack(spacing: 2) {
                ForEach(rows) { row in
                    rowView(row)
                        .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.96, anchor: .top)))
                }
                if rows.isEmpty {
                    Label("Nothing playing nearby", systemImage: "hifispeaker.2")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 12)
                        .transition(.opacity)
                }
                let playing = Set(rows.map { $0.name.lowercased() })
                let others = network.devices.filter { !playing.contains($0.name.lowercased()) }
                if !others.isEmpty {
                    Text("On your Wi-Fi")
                        .font(.caption2.weight(.semibold))
                        .textCase(.uppercase)
                        .foregroundStyle(.tertiary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 8)
                        .padding(.top, 10)
                    ForEach(others) { device in
                        deviceRow(device)
                            .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .animation(reduceMotion ? NotchMotion.reduced : NotchMotion.open, value: rows.map(\.id))
            .animation(NotchMotion.swap, value: rows.map(\.isCurrent))
            .animation(reduceMotion ? NotchMotion.reduced : NotchMotion.open, value: network.devices)
        }
        .scrollIndicators(.never)
        // Visor: as over the calendar, a scroll here never counts as the swipe up that closes the notch.
        .onHover { vm.isOverScrollingList = $0 }
        .onAppear { network.start() }
        .task(id: network.devices) { await airPlay.refresh() }
        .onChange(of: music.isPlaying) { Task { await airPlay.refresh() } }
        .onDisappear {
            network.stop()
            vm.isOverScrollingList = false
        }
    }

    private func deviceRow(_ device: NetworkDevices.Device) -> some View {
        HStack(spacing: 10) {
            Image(systemName: device.kind.icon)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: 28, height: 28)
                .background(Circle().fill(.white.opacity(0.05)))
            Text(device.name)
                .font(.callout)
                .foregroundStyle(.white.opacity(0.85))
                .lineLimit(1)
            Spacer(minLength: 4)
            Text(device.via)
                .font(.caption2)
                .foregroundStyle(.tertiary)
            if let speaker = airPlay.speaker(named: device.name) {
                AirPlayControls(speaker: speaker, isPlaying: airPlay.isPlaying)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .accessibilityElement(children: .contain)
    }

    private func rowView(_ row: Row) -> some View {
        HStack(spacing: 10) {
            Image(systemName: row.icon)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(row.isCurrent ? Color.effectiveAccent : .secondary)
                .frame(width: 28, height: 28)
                .background(Circle().fill(.white.opacity(row.isCurrent ? 0.12 : 0.06)))
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 5) {
                    Text(row.name)
                        .font(.caption2.weight(.semibold))
                        .textCase(.uppercase)
                        .foregroundStyle(.secondary)
                    if row.isPlaying {
                        Image(systemName: "waveform")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundStyle(Color.effectiveAccent)
                            .symbolEffect(.variableColor.iterative, isActive: !reduceMotion)
                            .transition(.opacity.combined(with: .scale))
                    }
                }
                Text(row.title)
                    .font(.callout.weight(.medium))
                    .foregroundStyle(.white)
                    .contentTransition(.opacity)
                if !row.artist.isEmpty {
                    Text(row.artist)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .contentTransition(.opacity)
                }
            }
            .lineLimit(1)
            .animation(NotchMotion.swap, value: row.title)
            Spacer(minLength: 4)
            HoverButton(icon: row.isPlaying ? "pause.fill" : "play.fill", iconColor: .white, action: row.toggle)
                .accessibilityLabel(row.isPlaying ? Text("Pause \(row.name)") : Text("Play \(row.name)"))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background {
            if row.isCurrent {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(.white.opacity(0.07))
                    .matchedGeometryEffect(id: "selection", in: selection)
            }
        }
        .hoverHighlight(RoundedRectangle(cornerRadius: 12, style: .continuous), opacity: 0.05)
        .contentShape(Rectangle())
        .onTapGesture(perform: row.select)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(row.isCurrent ? [.isButton, .isSelected] : .isButton)
        .accessibilityHint(Text("Control from the notch"))
    }
}

/// Play/pause and volume for a speaker the Music app can AirPlay to.
private struct AirPlayControls: View {
    let speaker: MusicAirPlay.Speaker
    let isPlaying: Bool
    @State private var volume = 0.0
    @State private var dragging = false

    var body: some View {
        let playing = speaker.isSelected && isPlaying
        HStack(spacing: 4) {
            if speaker.isSelected {
                CustomSlider(
                    value: $volume, range: 0...1, color: .white,
                    dragging: $dragging, lastDragged: .constant(.distantPast),
                    onValueChange: { level in Task { await MusicAirPlay.shared.setVolume(level, on: speaker) } }
                )
                .frame(width: 48, height: 8)
                .accessibilityElement()
                .accessibilityLabel(Text("\(speaker.name) volume"))
                .accessibilityValue(Text("\(Int(volume * 100)) percent"))
                .accessibilityAdjustableAction { direction in
                    volume = min(1, max(0, volume + (direction == .increment ? 0.1 : -0.1)))
                    Task { await MusicAirPlay.shared.setVolume(volume, on: speaker) }
                }
            }
            HoverButton(icon: playing ? "pause.fill" : "play.fill", iconColor: .white) {
                Task { await MusicAirPlay.shared.togglePlay(speaker) }
            }
            .accessibilityLabel(playing ? Text("Pause \(speaker.name)") : Text("Play on \(speaker.name)"))
        }
        // Music's value, except while the user is dragging.
        .onAppear { volume = speaker.volume }
        .onChange(of: speaker.volume) { _, level in if !dragging { volume = level } }
    }
}
