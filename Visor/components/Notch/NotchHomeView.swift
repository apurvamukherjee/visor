import CoreAudio
import Defaults
import SwiftUI

// MARK: - Music Player Components

struct MusicPlayerView: View {
    @EnvironmentObject var vm: VisorViewModel
    let albumArtNamespace: Namespace.ID

    var body: some View {
        HStack {
            AlbumArtView(vm: vm, albumArtNamespace: albumArtNamespace).padding(.all, 5)
            MusicControlsView().drawingGroup().compositingGroup()
        }
    }
}

struct AlbumArtView: View {
    @ObservedObject var musicManager = MusicManager.shared
    @ObservedObject var vm: VisorViewModel
    let albumArtNamespace: Namespace.ID
    @Default(.vinylMode) private var vinylMode

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            if Defaults[.lightingEffect] {
                albumArtBackground
            }
            albumArtButton
        }
    }

    private var albumArtBackground: some View {
        Image(nsImage: musicManager.albumArt)
            .resizable()
            .clipped()
            .clipShape(
                RoundedRectangle(
                    cornerRadius: Defaults[.cornerRadiusScaling]
                        ? MusicPlayerImageSizes.cornerRadiusInset.opened
                        : MusicPlayerImageSizes.cornerRadiusInset.closed)
            )
            .aspectRatio(1, contentMode: .fit)
            .scaleEffect(x: 1.3, y: 1.4)
            .rotationEffect(.degrees(92))
            .blur(radius: 40)
            .flattenedBlur(spill: 150)
            .opacity(musicManager.isPlaying ? 0.5 : 0)
    }

    private var albumArtButton: some View {
        ZStack {
            Button {
                musicManager.openMusicApp()
            } label: {
                ZStack(alignment: .bottomTrailing) {
                    if vinylMode {
                        vinylDisc
                    } else {
                        albumArtImage
                        appIconOverlay
                    }
                }
            }
            .buttonStyle(PlainButtonStyle())
            .scaleEffect(musicManager.isPlaying ? 1 : 0.85)

            albumArtDarkOverlay
        }
    }

    private var albumArtDarkOverlay: some View {
        Rectangle()
            .aspectRatio(1, contentMode: .fit)
            .foregroundColor(Color.black)
            .blur(radius: 50)
            .flattenedBlur(spill: 150)
            .opacity(musicManager.isPlaying ? 0 : 0.8)
    }

    private var albumArtImage: some View {
        Image(nsImage: musicManager.albumArt)
            .resizable()
            .aspectRatio(1, contentMode: .fit)
            .matchedGeometryEffect(id: "albumArt", in: albumArtNamespace)
            .clipped()
            .clipShape(
                RoundedRectangle(
                    cornerRadius: Defaults[.cornerRadiusScaling]
                        ? MusicPlayerImageSizes.cornerRadiusInset.opened
                        : MusicPlayerImageSizes.cornerRadiusInset.closed)
            )
    }

    // The source-app badge is left off in vinyl mode: pinned bottom-trailing,
    // it would sit outside the round disc, and the tonearm already shows
    // whether the record is playing.
    private var vinylDisc: some View {
        VinylDisc(
            isSpinning: musicManager.isPlaying,
            tint: musicManager.avgColor,
            artwork: musicManager.albumArt.cgImage(forProposedRect: nil, context: nil, hints: nil)
        )
        .aspectRatio(1, contentMode: .fit)
        .matchedGeometryEffect(id: "albumArt", in: albumArtNamespace)
    }

    @ViewBuilder
    private var appIconOverlay: some View {
        if vm.notchState == .open && !musicManager.usingAppIconForArtwork {
            AppIcon(for: musicManager.bundleIdentifier ?? "com.apple.Music")
                .resizable().scaledToFill()
                .frame(width: 30, height: 30)
                .offset(x: 10, y: 10)
                .transition(.scale.combined(with: .opacity))
                .zIndex(2)
        }
    }
}

struct MusicControlsView: View {
    @ObservedObject var musicManager = MusicManager.shared
    @ObservedObject private var battery = BatteryStatusViewModel.shared
        @EnvironmentObject var vm: VisorViewModel
        @ObservedObject var webcamManager = WebcamManager.shared
    @State private var sliderValue: Double = 0
    @State private var dragging: Bool = false
    @State private var lastDragged: Date = .distantPast
    @Default(.musicControlSlots) private var slotConfig
    @Default(.enableLyrics) private var enableLyrics
    @Default(.lyricsDisplays) private var lyricsDisplays

    var body: some View {
        VStack(alignment: .leading) {
            songInfoAndSlider
            slotToolbar
        }
        .buttonStyle(PlainButtonStyle())
    }

    private var songInfoAndSlider: some View {
        GeometryReader { geo in
            VStack(alignment: .leading, spacing: 4) {
                songInfo(width: geo.size.width)
                musicSlider
            }
        }
        .padding(.top, 10)
        .padding(.leading, 5)
    }

    private func songInfo(width: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            MarqueeText(
                $musicManager.songTitle, font: .headline, nsFont: .headline, textColor: .white,
                frameWidth: width)
            MarqueeText(
                $musicManager.artistName,
                font: .headline,
                nsFont: .headline,
                textColor: Defaults[.playerColorTinting]
                    ? Color(nsColor: musicManager.avgColor)
                        .ensureMinimumBrightness(factor: 0.6) : .gray,
                frameWidth: width
            )
            .fontWeight(.medium)
            if enableLyrics && lyricsDisplays.includes(screenUUID: vm.screenUUID) {
                // Visor: paused, the line reads elapsedTime directly, so the
                // timeline has nothing to do.
                TimelineView(.animation(minimumInterval: 0.25, paused: !musicManager.isPlaying)) { timeline in
                    let currentElapsed: Double = {
                        guard musicManager.isPlaying else { return musicManager.elapsedTime }
                        let delta = timeline.date.timeIntervalSince(musicManager.timestampDate)
                        let progressed = musicManager.elapsedTime + (delta * musicManager.playbackRate)
                        return min(max(progressed, 0), musicManager.songDuration)
                    }()
                    let line: String = {
                        if musicManager.isFetchingLyrics { return "Loading lyrics…" }
                        if !musicManager.syncedLyrics.isEmpty {
                            return musicManager.lyricLine(at: currentElapsed)
                        }
                        let trimmed = musicManager.currentLyrics.trimmingCharacters(in: .whitespacesAndNewlines)
                        return trimmed.isEmpty ? "No lyrics found" : trimmed.replacingOccurrences(of: "\n", with: " ")
                    }()
                    let isPersian = line.unicodeScalars.contains { scalar in
                        let v = scalar.value
                        return v >= 0x0600 && v <= 0x06FF
                    }
                    MarqueeText(
                        .constant(line),
                        font: .subheadline,
                        nsFont: .subheadline,
                        textColor: musicManager.isFetchingLyrics ? .gray.opacity(0.7) : .gray,
                        frameWidth: width
                    )
                    .font(isPersian ? .custom("Vazirmatn-Regular", size: NSFont.preferredFont(forTextStyle: .subheadline).pointSize) : .subheadline)
                    .lineLimit(1)
                    .opacity(musicManager.isPlaying ? 1 : 0)
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
        }
    }

    private var musicSlider: some View {
        // Visor: `nil` means every display frame, so the paused slider used to
        // redraw at 60-120 Hz. Once a second still catches a seek made elsewhere.
        TimelineView(.animation(minimumInterval: musicManager.isPlaying && !battery.shouldSaveEnergy ? 0.1 : 1)) { timeline in
            MusicSliderView(
                sliderValue: $sliderValue,
                duration: $musicManager.songDuration,
                lastDragged: $lastDragged,
                color: musicManager.avgColor,
                dragging: $dragging,
                currentDate: timeline.date,
                timestampDate: musicManager.timestampDate,
                elapsedTime: musicManager.elapsedTime,
                playbackRate: musicManager.playbackRate,
                isPlaying: musicManager.isPlaying,
                canSeek: musicManager.canSeek,
                onDragChange: { MusicManager.shared.scrub(to: $0) }
            ) { newValue in
                MusicManager.shared.seek(to: newValue)
            }
            .padding(.top, 5)
            .frame(height: 36)
        }
    }

    private var slotToolbar: some View {
        let slots = activeSlots
        return HStack(spacing: 6) {
            ForEach(Array(slots.enumerated()), id: \.offset) { _, slot in
                slotView(for: slot)
            }
        }
        .frame(maxWidth: .infinity, alignment: .center)
    }

    private var activeSlots: [MusicControlButton] {
        // Visor: nothing ever wrote musicControlSlotLimit, so the limit was always its default of 5.
        let limit = MusicControlButton.maxSlotCount
        let result = Array((slotConfig.map(\.current) + Array(repeating: .none, count: limit)).prefix(limit))
        // If a side panel and camera are both visible alongside music, hide the edge slots
        let shouldHideEdges = HomePanel.current != nil && Defaults[.showMirror] && webcamManager.cameraAvailable && vm.isCameraExpanded
        if shouldHideEdges {
            return Array(result.dropFirst().dropLast())
        }

        return result
    }

    @ViewBuilder
    private func slotView(for slot: MusicControlButton) -> some View {
        switch slot {
        case .shuffle:
            HoverButton(icon: "shuffle", iconColor: musicManager.isShuffled ? .red : .primary, scale: .medium) {
                MusicManager.shared.toggleShuffle()
            }
        case .previous:
            HoverButton(icon: "backward.fill", scale: .medium) {
                MusicManager.shared.previousTrack()
            }
        case .playPause:
            HoverButton(icon: musicManager.isPlaying ? "pause.fill" : "play.fill", scale: .large) {
                MusicManager.shared.togglePlay()
            }
        case .next:
            HoverButton(icon: "forward.fill", scale: .medium) {
                MusicManager.shared.nextTrack()
            }
        case .repeatMode:
            HoverButton(
                icon: musicManager.repeatMode == .one ? "repeat.1" : "repeat",
                iconColor: musicManager.repeatMode == .off ? .primary : .red,
                scale: .medium
            ) {
                MusicManager.shared.toggleRepeat()
            }
        case .volume:
            VolumeControlView()
        case .favorite:
            FavoriteControlButton()
        case .output:
            AudioOutputButton()
        case .none, .goBackward, .goForward:
            Color.clear.frame(height: 1)
        }
    }
}

struct FavoriteControlButton: View {
    @ObservedObject var musicManager = MusicManager.shared

    var body: some View {
        HoverButton(icon: iconName, iconColor: iconColor, scale: .medium) {
            MusicManager.shared.toggleFavoriteTrack()
        }
        .disabled(!musicManager.canFavoriteTrack)
        .opacity(musicManager.canFavoriteTrack ? 1 : 0.35)
    }

    private var iconName: String {
        musicManager.isFavoriteTrack ? "heart.fill" : "heart"
    }

    private var iconColor: Color {
        musicManager.isFavoriteTrack ? .red : .primary
    }
}

// MARK: - Audio Output

/// Shows where sound is going and switches it from a popover. While the
/// popover is up the notch stays open, the same way the battery menu does.
struct AudioOutputButton: View {
    @EnvironmentObject private var vm: VisorViewModel
    @State private var devices: [AudioOutputDevice] = []
    @State private var currentID = AudioOutputs.currentID()
    @State private var showingPicker = false

    var body: some View {
        HoverButton(icon: devices.first { $0.id == currentID }?.symbol ?? "airplayaudio", scale: .medium) {
            devices = AudioOutputs.list()
            currentID = AudioOutputs.currentID()
            showingPicker.toggle()
        }
        .help(MusicControlButton.output.label)
        .popover(isPresented: $showingPicker, arrowEdge: .bottom) {
            VStack(alignment: .leading, spacing: 2) {
                ForEach(devices) { device in
                    Button {
                        AudioOutputs.select(device)
                        currentID = AudioOutputs.currentID()
                        showingPicker = false
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: device.symbol)
                                .frame(width: 18)
                            Text(device.name)
                                .lineLimit(1)
                            Spacer(minLength: 12)
                            if device.id == currentID {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(Color.effectiveAccent)
                            }
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(PlainButtonStyle())
                }
            }
            .padding(6)
            .frame(minWidth: 220)
        }
        .onAppear { devices = AudioOutputs.list() }
        .onChange(of: showingPicker) { _, showing in
            vm.isPopoverActive = showing
        }
        .onDisappear { vm.isPopoverActive = false }
    }
}

// MARK: - Volume Control View

struct VolumeControlView: View {
    @ObservedObject var musicManager = MusicManager.shared
    @State private var volumeSliderValue: Double = 0.5
    @State private var dragging: Bool = false
    @State private var showVolumeSlider: Bool = false
    @State private var lastVolumeUpdateTime: Date = Date.distantPast
    private let volumeUpdateThrottle: TimeInterval = 0.1

    var body: some View {
        HStack(spacing: 4) {
            Button {
                if musicManager.volumeControlSupported {
                    withAnimation(.snappy(duration: 0.2)) {
                        showVolumeSlider.toggle()
                    }
                }
            } label: {
                Image(systemName: volumeIcon, variableValue: volumeSliderValue)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(musicManager.volumeControlSupported ? .white : .gray)
                    .frame(width: 24, height: 24)
                    .hoverHighlight(Capsule(), opacity: 0.12)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressableButtonStyle())
            .disabled(!musicManager.volumeControlSupported)
            .frame(width: 24)

            if showVolumeSlider && musicManager.volumeControlSupported {
                CustomSlider(
                    value: $volumeSliderValue,
                    range: 0.0...1.0,
                    color: .white,
                    dragging: $dragging,
                    lastDragged: .constant(Date.distantPast),
                    onValueChange: { newValue in
                        MusicManager.shared.setVolume(to: newValue)
                    },
                    onDragChange: { newValue in
                        let now = Date()
                        if now.timeIntervalSince(lastVolumeUpdateTime) > volumeUpdateThrottle {
                            MusicManager.shared.setVolume(to: newValue)
                            lastVolumeUpdateTime = now
                        }
                    }
                )
                .frame(width: 48, height: 8)
                .transition(.scale.combined(with: .opacity))
            }
        }
        .clipped()
        .onReceive(musicManager.$volume) { volume in
            if !dragging {
                volumeSliderValue = volume
            }
        }
        .onReceive(musicManager.$volumeControlSupported) { supported in
            if !supported {
                withAnimation(.smooth(duration: 0.2)) {
                    showVolumeSlider = false
                }
            }
        }
        .onChange(of: showVolumeSlider) { _, isShowing in
            if isShowing {
                // Sync volume from app when slider appears
                Task {
                    await MusicManager.shared.syncVolumeFromActiveApp()
                }
            }
        }
    }

    private var volumeIcon: String {
        if !musicManager.volumeControlSupported {
            return "speaker.slash"
        }
        return volumeSliderValue == 0 ? "speaker.slash.fill" : "speaker.wave.3.fill"
    }
}

// MARK: - Main View

struct NotchHomeView: View {
    @EnvironmentObject var vm: VisorViewModel
    @ObservedObject var webcamManager = WebcamManager.shared
    @ObservedObject var coordinator = VisorViewCoordinator.shared
    @Default(.showCalendar) private var showCalendar
    @Default(.showTasks) private var showTasks
    @Default(.homePanel) private var homePanel
    let albumArtNamespace: Namespace.ID

    var body: some View {
        Group {
            if !coordinator.firstLaunch {
                mainContent
            }
        }
        // simplified: use a straightforward opacity transition
        .transition(.opacity)
    }

    private var shouldShowCamera: Bool {
        Defaults[.showMirror] && webcamManager.cameraAvailable && vm.isCameraExpanded
    }

    private var mainContent: some View {
        let panel = HomePanel.resolve(calendar: showCalendar, tasks: showTasks, chosen: homePanel)
        return HStack(alignment: .top, spacing: (shouldShowCamera && panel != nil) ? 10 : 15) {
            MusicPlayerView(albumArtNamespace: albumArtNamespace)

            // Visor: calendar and tasks take turns in one fixed-width slot, so
            // switching never widens the open notch.
            if let panel {
                Group {
                    switch panel {
                    case .calendar: CalendarView()
                    case .tasks: TasksPanelView()
                    }
                }
                .frame(width: shouldShowCamera ? 170 : 215)
                .onHover { isHovering in
                    vm.isOverScrollingList = isHovering
                }
                .onDisappear { vm.isOverScrollingList = false }
                .transition(.opacity)
            }

            if shouldShowCamera {
                CameraPreviewView(webcamManager: webcamManager)
                    .scaledToFit()
                    .opacity(vm.notchState == .closed ? 0 : 1)
                    .animation(.interactiveSpring(response: 0.32, dampingFraction: 0.76, blendDuration: 0), value: shouldShowCamera)
            }
        }
        .transition(.asymmetric(insertion: .opacity.combined(with: .move(edge: .top)), removal: .opacity))
    }
}

struct MusicSliderView: View {
    @Binding var sliderValue: Double
    @Binding var duration: Double
    @Binding var lastDragged: Date
    var color: NSColor
    @Binding var dragging: Bool
    let currentDate: Date
    let timestampDate: Date
    let elapsedTime: Double
    let playbackRate: Double
    let isPlaying: Bool
    var canSeek: Bool = true
    var onDragChange: ((Double) -> Void)?
    var onValueChange: (Double) -> Void

    var body: some View {
        VStack {
            CustomSlider(
                value: $sliderValue,
                range: 0...duration,
                color: Defaults[.sliderColor] == SliderColorEnum.albumArt
                    ? Color(nsColor: color).ensureMinimumBrightness(factor: 0.8)
                    : Defaults[.sliderColor] == SliderColorEnum.accent ? .effectiveAccent : .white,
                dragging: $dragging,
                lastDragged: $lastDragged,
                onValueChange: onValueChange,
                onDragChange: onDragChange
            )
            .frame(height: 10, alignment: .center)
            .allowsHitTesting(canSeek)

            HStack {
                Text(timeString(from: sliderValue))
                Spacer()
                Text(timeString(from: duration))
            }
            .fontWeight(.medium)
            .foregroundColor(
                Defaults[.playerColorTinting]
                    ? Color(nsColor: color).ensureMinimumBrightness(factor: 0.6) : .gray
            )
            .font(.caption)
        }
        .onChange(of: currentDate) {
           guard !dragging, timestampDate.timeIntervalSince(lastDragged) > -1 else { return }
            sliderValue = MusicManager.shared.estimatedPlaybackPosition(at: currentDate)
        }
    }

    func timeString(from seconds: Double) -> String {
        let whole = Int(seconds)
        return Duration.seconds(whole).formatted(.time(pattern: whole >= 3600 ? .hourMinuteSecond : .minuteSecond))
    }
}

struct CustomSlider: View {
    @Binding var value: Double
    var range: ClosedRange<Double>
    var color: Color = .white
    @Binding var dragging: Bool
    @Binding var lastDragged: Date
    var onValueChange: ((Double) -> Void)?
    var onDragChange: ((Double) -> Void)?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let height = CGFloat(dragging ? 9 : 5)
            let rangeSpan = range.upperBound - range.lowerBound

            let progress = rangeSpan == .zero ? 0 : (value - range.lowerBound) / rangeSpan
            let filledTrackWidth = min(max(progress, 0), 1) * width

            ZStack(alignment: .leading) {
                Rectangle()
                    .fill(.gray.opacity(0.3))
                    .frame(height: height)

                Rectangle()
                    .fill(color)
                    .frame(width: filledTrackWidth, height: height)
            }
            .cornerRadius(height / 2)
            .frame(height: 10)
            .contentShape(Rectangle())
            // Visor: high priority, or the notch's swipe-down/up drags on the
            // whole notch take the mouse drag and the timeline never moves.
            .highPriorityGesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { gesture in
                        // Visor: once per drag. Starting an animation on every
                        // pointer move restarted the thickening each frame.
                        if !dragging { dragging = true }
                        let newValue = range.lowerBound + Double(gesture.location.x / width) * rangeSpan
                        value = min(max(newValue, range.lowerBound), range.upperBound)
                        onDragChange?(value)
                    }
                    .onEnded { _ in
                        onValueChange?(value)
                        dragging = false
                        lastDragged = Date()
                    }
            )
            // The notch's own spring, so the bar thickens like the notch opens.
            .animation(reduceMotion ? nil : .spring(response: 0.38, dampingFraction: 0.8), value: dragging)
        }
    }
}

private extension View {
    // Visor: a blur is re-run every frame anything near it redraws, and the
    // player's slider redraws ten times a second. Flattened, the blur runs
    // once per cover (or size change) and the result is composited as a
    // plain bitmap. drawingGroup clips to the view's frame, so the frame is
    // grown by `spill` first to keep the soft edge (about 3x the radius).
    func flattenedBlur(spill: CGFloat) -> some View {
        padding(spill).drawingGroup().padding(-spill)
    }
}
