import Defaults
import SwiftUI

/// The lock screen's display-only half: the backdrop behind the cover and the
/// lyrics themselves. Its window ignores the mouse while the screen is locked.
struct LockScreenStageView: View {
    let screenSize: CGSize

    @EnvironmentObject private var controller: LockScreenPlayer
    @ObservedObject private var music = MusicManager.shared
    @Default(.lockScreenLook) private var preferredLook
    private var look: LockScreenLook { controller.shownLook }
    @Default(.lockScreenLyricHighlight) private var highlight
    @Default(.lockScreenBackdrop) private var backdrop
    @Default(.lockScreenLyricsAlbumColor) private var albumColor

    private var layout: LockScreenLayout { LockScreenLayout(size: screenSize, look: look) }
    private func scaled(_ value: CGFloat) -> CGFloat { layout.scaled(value) }

    private var hasMedia: Bool { music.isPlaying || !music.isPlayerIdle || controller.isPreview }
    private var tint: Color { albumColor ? Color(nsColor: music.palette.first ?? .white) : .white }

    var body: some View {
        ZStack {
            if controller.isPreview { previewChrome }
            if hasMedia {
                backdropFill
                    .frame(width: screenSize.width, height: screenSize.height)
                    .clipped()
                    .mask(backdropMask)
                if look == .lyrics {
                    ZStack {
                        lyrics
                            // A new song starts a fresh column: the last one's measured
                            // line heights would put this song's lines in the wrong place.
                            .id("\(music.songTitle)|\(music.artistName)")
                            .transition(.opacity.combined(with: .offset(y: scaled(14))))
                    }
                    .frame(width: layout.lyrics.width, height: layout.lyrics.height)
                        .position(x: layout.lyrics.midX, y: layout.lyrics.midY)
                        .transition(lyricsTransition)
                }
            }
        }
        .frame(width: screenSize.width, height: screenSize.height)
        .animation(.smooth(duration: 0.4), value: look)
        .animation(.smooth(duration: 0.5), value: music.songTitle)
        .animation(.smooth(duration: 0.8), value: backdrop)
        .animation(.smooth, value: hasMedia)
        .contentShape(Rectangle())
        // Reachable only in the preview; on the lock screen the window takes no clicks.
        .onTapGesture { controller.endPreview() }
        .preferredColorScheme(.dark)
    }

    // MARK: Backdrop

    @ViewBuilder private var backdropFill: some View {
        switch backdrop {
        case .wallpaper:
            Color.clear
        case .dim:
            Color.black.opacity(0.66)
        case .cover:
            Image(nsImage: music.albumArt)
                .resizable()
                .scaledToFill()
                .frame(width: screenSize.width, height: screenSize.height)
                .blur(radius: scaled(70), opaque: true)
                .saturation(1.3)
                .overlay(Color.black.opacity(0.4))
        case .aura:
            let first = Color(nsColor: music.palette.first ?? .white)
            let last = Color(nsColor: music.palette.last ?? .white)
            ZStack {
                Color.black.opacity(0.6)
                RadialGradient(
                    colors: [first.opacity(0.7), first.opacity(0)], center: UnitPoint(x: 0.3, y: 0.45),
                    startRadius: 0, endRadius: screenSize.width * 0.42
                )
                RadialGradient(
                    colors: [last.opacity(0.6), last.opacity(0)], center: UnitPoint(x: 0.72, y: 0.6),
                    startRadius: 0, endRadius: screenSize.width * 0.4
                )
            }
        }
    }

    /// An oval that has faded out before it reaches the clock above or the
    /// password field below. Those are drawn by macOS under this window, so
    /// anything opaque over them would hide them.
    private var backdropMask: some View {
        EllipticalGradient(
            stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.55), .init(color: .clear, location: 1)],
            center: .center, startRadiusFraction: 0, endRadiusFraction: 0.5
        )
        .frame(width: screenSize.width * 1.5, height: screenSize.height * 0.64)
        .position(x: screenSize.width / 2, y: screenSize.height * 0.53)
    }

    // MARK: Lyrics

    /// The lyrics sit where the centred cover was, so they come in only once
    /// the cover has slid out of their way, and leave before it slides back.
    private var lyricsTransition: AnyTransition {
        .asymmetric(
            insertion: .opacity.combined(with: .offset(x: scaled(40)))
                .animation(.spring(duration: 0.7, bounce: 0.1).delay(0.35)),
            removal: .opacity.combined(with: .offset(x: scaled(40))).animation(.smooth(duration: 0.22))
        )
    }

    @ViewBuilder private var lyrics: some View {
        let isSample = controller.isPreview && music.syncedLyrics.isEmpty
        let lines = isSample ? LockScreenPlayer.sampleLines : music.syncedLyrics
        if lines.isEmpty {
            // While the next song's lyrics are looked up, as Apple Music waits on them.
            LyricsWaiting(unit: layout.unit)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        } else {
            let texts = lines.map(\.text)
            TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !(music.isPlaying || isSample))) { timeline in
                let elapsed = isSample
                    ? timeline.date.timeIntervalSince(controller.previewStart)
                    .truncatingRemainder(dividingBy: LockScreenPlayer.previewLoop)
                    : music.estimatedPlaybackPosition(at: timeline.date)
                if let cursor = LyricTiming.cursor(lines: lines, at: elapsed) {
                    LockScreenLyrics(
                        texts: texts, cursor: highlight == .word ? cursor.wholeWords : cursor.wholeLine,
                        byWord: highlight == .word, tint: tint, unit: layout.unit
                    )
                    .equatable()
                }
            }
        }
    }

    // MARK: Preview

    /// Over the desktop there is no lock screen behind the player, so the
    /// preview stands one in: a dark screen and a clock where macOS puts its own.
    private var previewChrome: some View {
        ZStack {
            Color.black.opacity(0.72)
            TimelineView(.everyMinute) { timeline in
                VStack(spacing: 0) {
                    Text(timeline.date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)))
                        .font(.system(size: scaled(26), weight: .semibold))
                        .foregroundStyle(.white.opacity(0.72))
                    Text(timeline.date.formatted(.dateTime.hour().minute()))
                        .font(.system(size: scaled(128), weight: .medium))
                        .foregroundStyle(.white.opacity(0.55))
                }
            }
            .position(x: screenSize.width / 2, y: scaled(165))
            Text("Preview. Click anywhere to close.")
                .font(.system(size: scaled(13), weight: .medium))
                .foregroundStyle(.white.opacity(0.5))
                .position(x: screenSize.width / 2, y: screenSize.height - scaled(60))
        }
    }
}

/// Three dots breathing in turn, where the first line will be.
private struct LyricsWaiting: View {
    let unit: CGFloat

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30)) { timeline in
            let phase = timeline.date.timeIntervalSinceReferenceDate * 2.4
            HStack(spacing: 9 * unit) {
                ForEach(0 ..< 3) { dot in
                    let wave = (sin(phase - Double(dot) * 0.9) + 1) / 2
                    Circle()
                        .fill(.white.opacity(0.35 + 0.5 * wave))
                        .frame(width: 11 * unit, height: 11 * unit)
                        .scaleEffect(0.8 + 0.3 * wave)
                }
            }
        }
        // Where the line being sung rests: LockScreenLyrics' focus, 0.36 down a 490-point column.
        .offset(y: -69 * unit)
        .accessibilityLabel("Finding lyrics")
    }
}

private extension LyricCursor {
    /// Without the progress inside the word, so the lyrics are not rebuilt on every frame.
    var wholeWords: LyricCursor { LyricCursor(line: line, word: word, wordProgress: 0, wordDuration: wordDuration) }

    /// Only whether the line has started, for lyrics lit a line at a time.
    var wholeLine: LyricCursor { LyricCursor(line: line, word: min(word, 0), wordProgress: 0) }
}
