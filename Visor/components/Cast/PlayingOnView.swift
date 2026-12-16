import SwiftUI

/// What the Mac and every Cast device on the network are playing, by name.
/// Tapping a row hands the notch's player (seek, skip, volume) to it.
struct PlayingOnView: View {
    @ObservedObject var cast: CastController
    @ObservedObject private var music = MusicManager.shared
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
                        .padding(.top, 24)
                        .transition(.opacity)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .animation(reduceMotion ? NotchMotion.reduced : NotchMotion.open, value: rows.map(\.id))
            .animation(NotchMotion.swap, value: rows.map(\.isCurrent))
        }
        .scrollIndicators(.never)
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
