import AVFoundation
import Defaults
import EventKit
import KeyboardShortcuts
import SwiftUI

struct Media: View {
    @Default(.waitInterval) var waitInterval
    @Default(.mediaController) var mediaController
    @ObservedObject var coordinator = VisorViewCoordinator.shared
    @Default(.hideNotchOption) var hideNotchOption
    @Default(.enableSneakPeek) private var enableSneakPeek
    @Default(.sneakPeekStyles) var sneakPeekStyles
    @Default(.callPause) private var callPause
    @Default(.musicDisplays) private var musicDisplays
    @Default(.lyricsDisplays) private var lyricsDisplays
    @Default(.enableLyrics) private var enableLyrics

    var body: some View {
        Form {
            Section {
                Picker("Music Source", selection: $mediaController) {
                    ForEach(MediaControllerType.allCases) { controller in
                        Text(controller.rawValue).tag(controller)
                    }
                }
                .settingAnchor("mediaController")
                Defaults.Toggle(key: .castPlayback) {
                    Text("Show music playing on Chromecast and Google Cast speakers")
                }
                .settingAnchor("castPlayback")
                Defaults.Toggle(key: .liveScrubbing) {
                    Text("Play from where you drag the timeline")
                }
                .settingAnchor("liveScrubbing")
            } header: {
                Text("Media Source")
            } footer: {
                Text(
                    "'Now Playing' was the only option on previous versions and works with all media apps."
                )
                .foregroundStyle(.secondary)
                .font(.caption)
            }

            Section {
                Picker("Pause music when the mic is on", selection: $callPause) {
                    ForEach(CallPause.allCases, id: \.self) { Text($0.label).tag($0) }
                }
                .settingAnchor("callPause")
            } header: {
                Text("Calls")
            } footer: {
                Text("“During calls” means a calendar event with a video link, or Zoom, Teams, FaceTime, Slack or Discord in use. "
                    + "The music plays again a few seconds after the mic turns off, unless you started it yourself.")
                    .foregroundStyle(.secondary)
                    .font(.caption)
            }

            Section {
                Toggle(
                    "Show music live activity",
                    isOn: $coordinator.musicLiveActivityEnabled.animation()
                )
                Picker("Show album art on", selection: $musicDisplays) {
                    ForEach(MusicDisplays.allCases) { option in
                        Text(option.rawValue).tag(option)
                    }
                }
                .disabled(!coordinator.musicLiveActivityEnabled)
                .settingAnchor("musicDisplays")
                Toggle("Show sneak peek on playback changes", isOn: $enableSneakPeek)
                Picker("Sneak Peek Style", selection: $sneakPeekStyles) {
                    ForEach(SneakPeekStyle.allCases) { style in
                        Text(style.rawValue).tag(style)
                    }
                }
                .settingAnchor("sneakPeekStyles")
                HStack {
                    Stepper(value: $waitInterval, in: 0...10, step: 1) {
                        HStack {
                            Text("Media inactivity timeout")
                            Spacer()
                            Text("\(Defaults[.waitInterval], specifier: "%.0f") seconds")
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                Picker(
                    selection: $hideNotchOption,
                    label:
                        HStack {
                            Text("Full screen behavior")
                            customBadge(text: "Beta")
                        }
                ) {
                    Text("Hide for all apps").tag(HideNotchOption.always)
                    Text("Hide for media app only").tag(
                        HideNotchOption.nowPlayingOnly)
                    Text("Never hide").tag(HideNotchOption.never)
                }
            } header: {
                Text("Media playback live activity")
            }

            Section {
                MusicSlotConfigurationView()
                Defaults.Toggle(key: .enableLyrics) {
                    HStack {
                        Text("Show lyrics below artist name")
                        customBadge(text: "Beta")
                    }
                }
                .settingAnchor("enableLyrics")
                Picker("Show lyrics on", selection: $lyricsDisplays) {
                    ForEach(MusicDisplays.allCases) { option in
                        Text(option.rawValue).tag(option)
                    }
                }
                .disabled(!enableLyrics)
                .settingAnchor("lyricsDisplays")
            } header: {
                Text("Media controls")
            }  footer: {
                Text(
                    "Customize which controls appear in the music player. Volume expands when active. "
                        + "When a player sends a small cover, as browsers do for YouTube Music, the song's title "
                        + "and artist are sent to YouTube Music to fetch a sharper one."
                )
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            EdgeGlowSettings()
        }
        .navigationTitle("Media")
    }
}
