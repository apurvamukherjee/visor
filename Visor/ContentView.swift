import Combine
import Defaults
import SwiftUI

@MainActor
struct ContentView: View {
    @EnvironmentObject var vm: VisorViewModel

    @ObservedObject var coordinator = VisorViewCoordinator.shared
    @ObservedObject var musicManager = MusicManager.shared
    @ObservedObject var batteryModel = BatteryStatusViewModel.shared
    @ObservedObject var timer = TimerManager.shared
    @ObservedObject var downloads = DownloadMonitor.shared
    @ObservedObject var devices = DeviceMonitor.shared
    @ObservedObject var meetings = MeetingMonitor.shared
    @ObservedObject var tasks = TaskMonitor.shared
    @ObservedObject var privacy = PrivacyMonitor.shared
    @ObservedObject var activities = ActivityCenter.shared
    @ObservedObject var capture = QuickCapture.shared
    @ObservedObject var whatsNew = WhatsNew.shared
    @ObservedObject var cockpit = AgentCockpit.shared
    // Visor: held, not observed, so their init reads the current level before the
    // first key press (showHUD reads rawBrightness directly). Observing them
    // re-rendered the whole notch on every system volume change.
    private let brightnessManager = BrightnessManager.shared
    private let volumeManager = VolumeManager.shared
    @State private var hoverTask: Task<Void, Never>?
    @State private var isHovering: Bool = false
    @State private var anyDropDebounceTask: Task<Void, Never>?

    @State private var gestureProgress: CGFloat = .zero
    /// One track change per swipe, however far it goes.
    @State private var swipeSkipped = false

    @State private var haptics: Bool = false
    /// Visor: a firmer click when a swipe passes the point that opens or
    /// closes the notch, once per swipe.
    @State private var thresholdHaptic: Bool = false
    @State private var swipeCrossed = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Namespace var albumArtNamespace

    @Default(.showNotHumanFace) var showNotHumanFace
    @Default(.liquidGlass) var liquidGlass
    @Default(.hoverPeek) var hoverPeek
    @Default(.peekOrder) private var peekOrder
    @Default(.peekSecondLine) private var peekSecondLine
    @Default(.visualizerStyle) var visualizerStyle
    @Default(.musicDisplays) private var musicDisplays

    private var spectrumSize: CGSize {
        switch visualizerStyle {
        case .bars: CGSize(width: 16, height: 12)
        case .wave, .dots: CGSize(width: 18, height: 12)
        case .pet: CGSize(width: 24, height: 18)
        }
    }
    @State private var isPeeking = false
    /// How long a peek stays before hovering on opens the notch fully.
    private static let peekHold: Duration = .seconds(1)

    // Shared interactive spring for movement/resizing to avoid conflicting animations
    private let animationSpring = Animation.interactiveSpring(response: 0.38, dampingFraction: 0.8, blendDuration: 0)

    private var topCornerRadius: CGFloat {
       ((vm.notchState == .open) && Defaults[.cornerRadiusScaling])
                ? cornerRadiusInsets.opened.top
                : cornerRadiusInsets.closed.top
    }

    private var currentNotchShape: NotchShape {
        NotchShape(
            topCornerRadius: topCornerRadius,
            bottomCornerRadius: ((vm.notchState == .open) && Defaults[.cornerRadiusScaling])
                ? cornerRadiusInsets.opened.bottom
                : cornerRadiusInsets.closed.bottom
        )
    }

    // Visor: the lines a hover peek shows, in the order chosen in Settings.
    private enum PeekLine {
        case timer(ClosedRange<Date>)
        case meeting(EventModel)
        case task(TodoItem)
        case event(EventModel)
        case music
    }

    private var peekLines: [PeekLine] {
        let now = Date()
        let meeting = meetings.active ?? CalendarManager.shared.nextMeeting(grace: 0)
            .flatMap { Calendar.current.isDateInToday($0.start) ? $0 : nil }
        var lines: [PeekLine] = []
        for kind in peekOrder {
            switch kind {
            case .timer:
                if let start = timer.startDate, let end = timer.endDate { lines.append(.timer(start...end)) }
            case .meeting:
                if let meeting { lines.append(.meeting(meeting)) }
            case .task:
                if let item = tasks.active { lines.append(.task(item)) }
            case .event:
                // The call already has its own line; this is the next thing besides it.
                let next = CalendarManager.shared.events
                    .filter { !$0.isAllDay && !$0.type.isReminder && $0.start > now && Calendar.current.isDateInToday($0.start)
                        && $0.id != meeting?.id }
                    .min { $0.start < $1.start }
                if let next { lines.append(.event(next)) }
            case .music:
                if musicManager.isPlaying { lines.append(.music) }
            }
            if lines.count == (peekSecondLine ? 2 : 1) { break }
        }
        return lines
    }

    private var peekLine: PeekLine? { peekLines.first }

    @ViewBuilder
    private func PeekLinesView(_ lines: [PeekLine]) -> some View {
        VStack(spacing: 2) {
            ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
                PeekLineView(line)
                    .font(index == 0 ? .subheadline : .caption)
                    .opacity(index == 0 ? 1 : 0.7)
            }
        }
    }

    @ViewBuilder
    private func PeekLineView(_ line: PeekLine) -> some View {
        HStack(spacing: 6) {
            switch line {
            case .timer(let range):
                Image(systemName: "timer")
                Text(timerInterval: range, countsDown: true).monospacedDigit()
            case .meeting(let meeting):
                Image(systemName: "video.fill")
                Text(meeting.title)
                if meeting.start > Date() {
                    Text(meeting.start, style: .relative).monospacedDigit()
                } else {
                    Text(meeting.meetingURL.flatMap(MeetingLink.provider) ?? String(localized: "Now"))
                }
            case .task(let item):
                Image(systemName: "checklist")
                Text(item.title)
                if let deadline = item.deadline {
                    Text(deadline, style: .relative)
                }
            case .event(let event):
                Image(systemName: "calendar")
                Text("\(event.start.formatted(date: .omitted, time: .shortened))  \(event.title)")
            case .music:
                Image(systemName: "music.note")
                Text("\(musicManager.songTitle) – \(musicManager.artistName)")
            }
        }
        .foregroundStyle(.gray)
        .lineLimit(1)
        .frame(maxWidth: computedChinWidth - 24)
    }

    // Visor: the camera and microphone dots, inside the right end of the
    // hardware notch's black, clear of the wings whatever they hold.
    @ViewBuilder
    private var privacyDots: some View {
        if vm.notchState == .closed, vm.effectiveClosedNotchHeight > 0,
           Defaults[.showPrivacyIndicators], privacy.cameraInUse || privacy.micInUse {
            HStack(spacing: 3) {
                if privacy.cameraInUse { Circle().fill(.green).frame(width: 6, height: 6) }
                if privacy.micInUse { Circle().fill(.orange).frame(width: 6, height: 6) }
            }
            .frame(height: vm.effectiveClosedNotchHeight)
            .offset(x: vm.closedNotchSize.width / 2 - 22)
            .transition(.opacity)
            .allowsHitTesting(false)
        }
    }

    // Visor: glass only while open. Closed, the island has to read as part of
    // the hardware notch, so the black layer fades back in over it. Open, the
    // glass samples a mostly black layer under it and carries a dark tint, so
    // it keeps its edge light but reads nearly as black as the notch itself.
    @ViewBuilder
    private var notchBackground: some View {
        if #available(macOS 26, *), liquidGlass {
            ZStack {
                Color.black.opacity(vm.notchState == .open ? Self.glassUnderlay : 1)
                if vm.notchState == .open {
                    Color.clear.glassEffect(.regular.tint(.black.opacity(Self.glassTint)), in: currentNotchShape)
                }
            }
        } else {
            Color.black
        }
    }

    /// How black the open Liquid Glass panel is: the layer the glass refracts,
    /// and the tint on the glass itself.
    private static let glassUnderlay: Double = 0.8
    private static let glassTint: Double = 0.8

    // Visor: the closed-notch activities, shared by the chin width and the
    // body so the two cannot drift apart.
    private var showsLockAnimation: Bool {
        coordinator.expandingView.type == .lock && coordinator.expandingView.show
    }

    // Visor: the padlock stays until unlock, yielding to the album cover and
    // to any other activity or HUD that briefly takes the slot.
    private var showsLockActivity: Bool {
        vm.notchState == .closed && (showsLockAnimation || (
            coordinator.isScreenLocked && Defaults[.lockScreenAnimation]
                && !coordinator.expandingView.show && !coordinator.sneakPeek.show && !showsMusicActivity
        ))
    }

    private var showsBatteryActivity: Bool {
        coordinator.expandingView.type == .battery && coordinator.expandingView.show
            && vm.notchState == .closed && Defaults[.showPowerStatusNotifications]
    }

    private var showsDeviceActivity: Bool {
        coordinator.expandingView.type == .device && coordinator.expandingView.show
            && vm.notchState == .closed && devices.connected != nil
    }

    private var showsMusicActivity: Bool {
        (!coordinator.expandingView.show || coordinator.expandingView.type == .music)
            && vm.notchState == .closed && (musicManager.isPlaying || !musicManager.isPlayerIdle)
            && coordinator.musicLiveActivityEnabled && !vm.hideOnClosed
            && musicDisplays.includes(screenUUID: vm.screenUUID)
    }

    private var wingAccessory: WingAccessory? {
        if meetings.active != nil { return .meeting }
        let activity = activities.top
        if let activity, activity.state == .waiting { return .activity(activity) }
        if let deadline = tasks.active?.deadline { return .task(deadline) }
        if let activity { return .activity(activity) }
        if let fraction = downloads.fraction { return .download(fraction) }
        if let start = timer.startDate, let end = timer.endDate { return .timer(start...end) }
        if timer.isRinging { return .bell }
        return nil
    }

    // Visor: a timer or download with nothing playing gets the wings to itself.
    private var showsAccessoryActivity: Bool {
        wingAccessory != nil && !coordinator.expandingView.show && vm.notchState == .closed
            && !vm.hideOnClosed && !showsMusicActivity
    }

    private var showsFace: Bool {
        wingAccessory == nil && !coordinator.expandingView.show && vm.notchState == .closed
            && (!musicManager.isPlaying && musicManager.isPlayerIdle) && Defaults[.showNotHumanFace]
            && !vm.hideOnClosed && !coordinator.isScreenLocked
    }

    // Visor: the square beside the closed notch (album art, face, padlock).
    private var wingSide: CGFloat {
        max(0, vm.effectiveClosedNotchHeight - 12)
    }

    private var wingWidth: CGFloat {
        wingAccessory?.needsTextWidth == true ? max(wingSide, WingAccessory.textWingWidth) : wingSide
    }

    // Visor: the music sneak peek in its inline style, which widens the notch.
    private var inlineExpanded: Bool {
        coordinator.expandingView.show && coordinator.expandingView.type == .music
            && Defaults[.sneakPeekStyles] == .inline
    }

    private var computedChinWidth: CGFloat {
        // Lock and battery are exclusive (one expanding view type), so battery can go first.
        if showsBatteryActivity { return 640 }
        if showsDeviceActivity { return DeviceLiveActivity.width }
        let hasWings = showsLockActivity || showsMusicActivity || showsAccessoryActivity || showsFace
        return vm.closedNotchSize.width + (hasWings ? 2 * wingWidth + 20 : 0)
    }

    var body: some View {
        // Calculate scale based on gesture progress only
        let gestureScale: CGFloat = {
            // Visor: with Reduce Motion on, a swipe no longer stretches the island.
            guard gestureProgress != 0, !reduceMotion else { return 1.0 }
            let scaleFactor = 1.0 + gestureProgress * 0.01
            return max(0.6, scaleFactor)
        }()

        ZStack(alignment: .top) {
            VStack(spacing: 0) {
                let mainLayout = NotchLayout()
                    .frame(alignment: .top)
                    .padding(
                        .horizontal,
                        vm.notchState == .open
                        ? Defaults[.cornerRadiusScaling]
                        ? (cornerRadiusInsets.opened.top) : (cornerRadiusInsets.opened.bottom)
                        : cornerRadiusInsets.closed.bottom
                    )
                    .padding([.horizontal, .bottom], vm.notchState == .open ? 12 : 0)
                    .background { notchBackground }
                    .clipShape(currentNotchShape)
                    .overlay(alignment: .top) {
                        Rectangle()
                            .fill(.black)
                            .frame(height: 1)
                            .padding(.horizontal, topCornerRadius)
                    }
                    .shadow(
                        color: ((vm.notchState == .open || isHovering) && Defaults[.enableShadow])
                            ? .black.opacity(0.7) : .clear, radius: Defaults[.cornerRadiusScaling] ? 6 : 4
                    )
                    .padding(
                        .bottom,
                        vm.effectiveClosedNotchHeight == 0 ? 10 : 0
                    )

                mainLayout
                    .overlay(alignment: .top) { privacyDots }
                    .frame(height: vm.notchState == .open ? vm.notchSize.height : nil)
                    .animation(
                        NotchMotion.state(open: vm.notchState == .open, reduceMotion: reduceMotion),
                        value: vm.notchState
                    )
                    .animation(.smooth, value: gestureProgress)
                    .animation(animationSpring, value: timer.isAlerting)
                    .animation(animationSpring, value: cockpit.isPending)
                    .contentShape(Rectangle())
                    .onHover { hovering in
                        handleHover(hovering)
                    }
                    .onTapGesture {
                        doOpen()
                    }
                    .conditionalModifier(Defaults[.enableGestures]) { view in
                        view
                            .panGesture(direction: .down) { translation, phase in
                                handleDownGesture(translation: translation, phase: phase)
                            }
                    }
                    .conditionalModifier(Defaults[.swipeToSkip] && Defaults[.enableGestures]) { view in
                        view
                            .panGesture(direction: .left) { translation, phase in
                                handleSkipGesture(translation: translation, phase: phase, forward: true)
                            }
                            .panGesture(direction: .right) { translation, phase in
                                handleSkipGesture(translation: translation, phase: phase, forward: false)
                            }
                    }
                    .conditionalModifier(Defaults[.closeGestureEnabled] && Defaults[.enableGestures]) { view in
                        view
                            .panGesture(direction: .up) { translation, phase in
                                handleUpGesture(translation: translation, phase: phase)
                            }
                    }
                    .onReceive(NotificationCenter.default.publisher(for: .sharingDidFinish)) { _ in
                        if vm.notchState == .open && !isHovering && !vm.isPopoverActive {
                            closeSoonIfIdle()
                        }
                    }
                    .onChange(of: vm.notchState) { _, newState in
                        if newState == .closed && isHovering {
                            withAnimation {
                                isHovering = false
                            }
                        }
                    }
                    .onChange(of: vm.isPopoverActive) {
                        if !vm.isPopoverActive && !isHovering && vm.notchState == .open && !SharingStateManager.shared.preventNotchClose {
                            closeSoonIfIdle()
                        }
                    }
                    .sensoryFeedback(.alignment, trigger: haptics)
                    .sensoryFeedback(.levelChange, trigger: thresholdHaptic)
                    .contextMenu { NotchContextMenu(view: coordinator.currentView, isOpen: vm.notchState == .open) }
                if vm.chinHeight > 0 {
                    Rectangle()
                        .fill(Color.black.opacity(0.01))
                        .frame(width: computedChinWidth, height: vm.chinHeight)
                }
            }
        }
        .padding(.bottom, 8)
        .frame(maxWidth: windowSize.width, maxHeight: windowSize.height, alignment: .top)
        .compositingGroup()
        .scaleEffect(
            x: gestureScale,
            y: gestureScale,
            anchor: .top
        )
        .animation(.smooth, value: gestureProgress)
        .background(dragDetector)
        .preferredColorScheme(.dark)
        .onChange(of: vm.anyDropZoneTargeting) { _, isTargeted in
            anyDropDebounceTask?.cancel()

            if isTargeted {
                if vm.notchState == .closed {
                    coordinator.currentView = .shelf
                    doOpen()
                }
                return
            }

            anyDropDebounceTask = Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(500))
                guard !Task.isCancelled else { return }

                if vm.dropEvent {
                    vm.dropEvent = false
                    return
                }

                vm.dropEvent = false
                if !SharingStateManager.shared.preventNotchClose {
                    vm.close()
                }
            }
        }
    }

    @ViewBuilder
    func NotchLayout() -> some View {
        VStack(alignment: .leading) {
            VStack(alignment: .leading) {
                if coordinator.helloAnimationRunning {
                    Spacer()
                    HelloAnimation(onFinish: {
                        vm.closeHello()
                    }).frame(
                        width: getClosedNotchSize().width,
                        height: 80
                    )
                    .padding(.top, 40)
                    Spacer()
                } else {
                    if showsLockActivity {
                        LockLiveActivity(
                            isLocked: showsLockAnimation ? coordinator.expandingView.value == 1 : true,
                            side: wingSide,
                            centerWidth: vm.closedNotchSize.width + -cornerRadiusInsets.closed.top
                        )
                        .frame(height: vm.effectiveClosedNotchHeight, alignment: .center)
                        // Blurs out as the album cover comes back in, rather
                        // than cutting to it.
                        .transition(.blurReplace)
                    } else if showsDeviceActivity, let device = devices.connected {
                        DeviceLiveActivity(device: device, notchHeight: vm.effectiveClosedNotchHeight)
                            .transition(.blurReplace)
                    } else if showsBatteryActivity {
                        HStack(spacing: 0) {
                            HStack {
                                Text(batteryModel.statusText)
                                    .font(.subheadline)
                                    .foregroundStyle(.white)
                            }

                            Rectangle()
                                .fill(.black)
                                .frame(width: vm.closedNotchSize.width + 10)

                            HStack {
                                VisorBatteryView(
                                    batteryWidth: 30,
                                    isCharging: batteryModel.isCharging,
                                    isInLowPowerMode: batteryModel.isInLowPowerMode,
                                    isPluggedIn: batteryModel.isPluggedIn,
                                    levelBattery: batteryModel.levelBattery,
                                    isForNotification: true
                                )
                            }
                            .frame(width: 76, alignment: .trailing)
                        }
                        .frame(height: vm.effectiveClosedNotchHeight, alignment: .center)
                      } else if coordinator.sneakPeek.show && Defaults[.inlineHUD] && (coordinator.sneakPeek.type != .music)
                                    && (coordinator.sneakPeek.type != .battery) && vm.notchState == .closed {
                          InlineHUD(type: $coordinator.sneakPeek.type, value: $coordinator.sneakPeek.value,
                                    hoverAnimation: $isHovering, gestureProgress: $gestureProgress)
                              .transition(.opacity)
                      } else if showsMusicActivity {
                          MusicLiveActivity()
                      } else if showsAccessoryActivity, let accessory = wingAccessory {
                          AccessoryLiveActivity(accessory)
                      } else if showsFace {
                          VisorFaceAnimation()
                       } else if vm.notchState == .open {
                           VisorHeader()
                               .frame(height: max(24, vm.effectiveClosedNotchHeight))
                               .opacity(gestureProgress != 0 ? 1.0 - min(abs(gestureProgress) * 0.1, 0.3) : 1.0)
                       } else {
                           Rectangle().fill(.clear).frame(width: vm.closedNotchSize.width - 20, height: vm.effectiveClosedNotchHeight)
                       }

                      if coordinator.sneakPeek.show {
                          if (coordinator.sneakPeek.type != .music) && (coordinator.sneakPeek.type != .battery)
                              && !Defaults[.inlineHUD] && vm.notchState == .closed {
                              SystemEventIndicatorModifier(
                                  eventType: $coordinator.sneakPeek.type,
                                  value: $coordinator.sneakPeek.value,
                                  sendEventBack: { newVal in
                                      coordinator.sneakPeek.type.applySystemValue(newVal)
                                  }
                              )
                              .padding(.bottom, 10)
                              .padding(.leading, 4)
                              .padding(.trailing, 8)
                          }
                          // Old sneak peek music
                          else if coordinator.sneakPeek.type == .music {
                              if vm.notchState == .closed && !vm.hideOnClosed && Defaults[.sneakPeekStyles] == .standard {
                                  HStack(alignment: .center) {
                                      Image(systemName: "music.note")
                                      GeometryReader { geo in
                                          MarqueeText(
                                              .constant(musicManager.songTitle + " - " + musicManager.artistName),
                                              textColor: Defaults[.playerColorTinting]
                                                  ? Color(nsColor: musicManager.avgColor).ensureMinimumBrightness(factor: 0.6) : .gray,
                                              minDuration: 1,
                                              frameWidth: geo.size.width
                                          )
                                      }
                                  }
                                  .foregroundStyle(.gray)
                                  .padding(.bottom, 10)
                              }
                          }
                      }

                      // An agent waiting on an answer comes first, even when the
                      // closed notch hides its content: its terminal prompt waits too.
                      if cockpit.isPending && vm.notchState == .closed {
                          CockpitSheet()
                              .padding(.top, 4)
                              .padding(.bottom, 10)
                              .transition(.scale(scale: 0.85, anchor: .top).combined(with: .opacity))
                      } else if timer.isAlerting && vm.notchState == .closed && !vm.hideOnClosed {
                          TimerAlertView()
                              .padding(.top, 4)
                              .padding(.bottom, 12)
                              .transition(.scale(scale: 0.85, anchor: .top).combined(with: .opacity))
                      } else if isPeeking && vm.notchState == .closed, peekLine != nil {
                          PeekLinesView(peekLines)
                              .padding(.bottom, 10)
                              .transition(.opacity.combined(with: .move(edge: .top)))
                      } else if vm.notchState == .closed, !vm.hideOnClosed, let banner = activities.banner {
                          BannerLine(banner: banner)
                              .padding(.bottom, 10)
                              .transition(.opacity.combined(with: .move(edge: .top)))
                              .id(banner.shownAt)
                      }
                  }
              }
              .conditionalModifier(
                  (coordinator.sneakPeek.show && (coordinator.sneakPeek.type == .music) && vm.notchState == .closed
                      && !vm.hideOnClosed && Defaults[.sneakPeekStyles] == .standard)
                  || (coordinator.sneakPeek.show && (coordinator.sneakPeek.type != .music) && (vm.notchState == .closed))
                  || (isPeeking && vm.notchState == .closed)
                  || (timer.isAlerting && vm.notchState == .closed && !vm.hideOnClosed)
                  || (cockpit.isPending && vm.notchState == .closed)
                  || (activities.banner != nil && vm.notchState == .closed && !vm.hideOnClosed)
              ) { view in
                  view
                      .fixedSize()
              }
              .zIndex(2)
            if vm.notchState == .open {
                VStack {
                    if cockpit.isPending {
                        CockpitSheet(width: 520)
                            .frame(maxWidth: .infinity)
                    } else if capture.isActive {
                        NotchCaptureView()
                    } else if whatsNew.isPending {
                        WhatsNewCard()
                    } else {
                        // Visor: tabs crossfade instead of cutting. A ZStack, so
                        // the outgoing tab sits under the incoming one rather
                        // than pushing it down while both are on screen.
                        ZStack(alignment: .top) {
                            Group {
                                switch coordinator.currentView {
                                case .home:
                                    NotchHomeView(albumArtNamespace: albumArtNamespace)
                                case .shelf:
                                    ShelfView()
                                case .dev:
                                    DevView()
                                case .cast:
                                    if let cast = MusicManager.shared.castController {
                                        PlayingOnView(cast: cast)
                                    }
                                }
                            }
                            .id(coordinator.currentView)
                            .transition(.opacity.animation(NotchMotion.swap))
                        }
                    }
                }
                // Visor: same spring as the notch shape, so the two land together.
                .transition(NotchMotion.content(reduceMotion: reduceMotion))
                .zIndex(1)
                .allowsHitTesting(vm.notchState == .open)
                .opacity(gestureProgress != 0 ? 1.0 - min(abs(gestureProgress) * 0.1, 0.3) : 1.0)
            }
        }
        .onDrop(of: [.fileURL, .url, .utf8PlainText, .plainText, .data], delegate: GeneralDropTargetDelegate(isTargeted: $vm.generalDropTargeting))
    }

    @ViewBuilder
    func VisorFaceAnimation() -> some View {
        HStack {
            HStack {
                Rectangle()
                    .fill(.clear)
                    .frame(width: wingSide, height: wingSide)
                Rectangle()
                    .fill(.black)
                    .frame(width: vm.closedNotchSize.width - 20)
                MinimalFaceFeatures()
            }
        }.frame(
            height: vm.effectiveClosedNotchHeight,
            alignment: .center
        )
    }

    @ViewBuilder
    func AccessoryLiveActivity(_ accessory: WingAccessory) -> some View {
        HStack {
            WingAccessoryLeading(accessory: accessory)
                .frame(width: wingWidth, height: wingSide)
            Rectangle()
                .fill(.black)
                .frame(width: vm.closedNotchSize.width + -cornerRadiusInsets.closed.top)
            WingAccessoryView(accessory: accessory)
                .frame(width: wingWidth, height: wingSide)
        }
        .frame(height: vm.effectiveClosedNotchHeight, alignment: .center)
        .transition(.blurReplace)
    }

    @ViewBuilder
    func MusicLiveActivity() -> some View {
        HStack {
            Image(nsImage: musicManager.albumArt)
                .resizable()
                .clipped()
                .clipShape(
                    RoundedRectangle(
                        cornerRadius: MusicPlayerImageSizes.cornerRadiusInset.closed)
                )
                .matchedGeometryEffect(id: "albumArt", in: albumArtNamespace)
                .frame(width: wingSide, height: wingSide)
                .frame(width: wingWidth, alignment: .leading)

            Rectangle()
                .fill(.black)
                .overlay(
                    HStack(alignment: .top) {
                        if coordinator.expandingView.show
                            && coordinator.expandingView.type == .music {
                            MarqueeText(
                                .constant(musicManager.songTitle),
                                textColor: Defaults[.coloredSpectrogram]
                                    ? Color(nsColor: musicManager.avgColor) : Color.gray,
                                minDuration: 0.4,
                                frameWidth: 100
                            )
                            .opacity(inlineExpanded ? 1 : 0)
                            Spacer(minLength: vm.closedNotchSize.width)
                            // Song Artist
                            Text(musicManager.artistName)
                                .lineLimit(1)
                                .truncationMode(.tail)
                                .foregroundStyle(
                                    Defaults[.coloredSpectrogram]
                                        ? Color(nsColor: musicManager.avgColor)
                                        : Color.gray
                                )
                                .opacity(inlineExpanded ? 1 : 0)
                        }
                    }
                )
                .frame(width: inlineExpanded ? 380 : vm.closedNotchSize.width + -cornerRadiusInsets.closed.top)

            HStack {
                if let accessory = wingAccessory {
                    WingAccessoryView(accessory: accessory)
                } else {
                    Rectangle()
                        .fill(
                            Defaults[.coloredSpectrogram]
                                ? Color(nsColor: musicManager.avgColor).gradient
                                : Color.gray.gradient
                        )
                        .frame(width: 50, alignment: .center)
                        .matchedGeometryEffect(id: "spectrum", in: albumArtNamespace)
                        .mask {
                            AudioSpectrumView(isPlaying: .constant(musicManager.isPlaying && !batteryModel.shouldSaveEnergy),
                                              style: visualizerStyle)
                                .frame(width: spectrumSize.width, height: spectrumSize.height)
                        }
                }
            }
            .frame(
                width: max(
                    0,
                    wingWidth
                        + gestureProgress / 2
                ),
                height: wingSide,
                alignment: .center
            )
        }
        .frame(
            height: vm.effectiveClosedNotchHeight,
            alignment: .center
        )
    }

    @ViewBuilder
    var dragDetector: some View {
        if Defaults[.visorShelf] && vm.notchState == .closed {
            Color.clear
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
        .onDrop(of: [.fileURL, .url, .utf8PlainText, .plainText, .data], isTargeted: $vm.dragDetectorTargeting) { providers in
            vm.dropEvent = true
            ShelfStateViewModel.shared.load(providers)
            return true
        }
        } else {
            EmptyView()
        }
    }

    private func doOpen() {
        withAnimation(NotchMotion.state(open: true, reduceMotion: reduceMotion)) {
            isPeeking = false
            vm.open()
        }
    }

    // MARK: - Hover Management

    private func handleHover(_ hovering: Bool) {
        if coordinator.firstLaunch { return }
        hoverTask?.cancel()

        if hovering {
            withAnimation(animationSpring) {
                isHovering = true
            }

            if vm.notchState == .closed && Defaults[.enableHaptics] {
                haptics.toggle()
            }

            // A timer alert or a waiting agent holds the notch closed, so
            // its buttons can be reached.
            guard vm.notchState == .closed,
                  !coordinator.sneakPeek.show,
                  !timer.isAlerting,
                  !cockpit.isPending,
                  Defaults[.openNotchOnHover] else { return }

            hoverTask = Task {
                try? await Task.sleep(for: .seconds(Defaults[.minimumHoverDuration]))
                guard !Task.isCancelled,
                      vm.notchState == .closed,
                      isHovering,
                      !coordinator.sneakPeek.show,
                      !timer.isAlerting,
                      !cockpit.isPending else { return }

                if hoverPeek, peekLine != nil {
                    withAnimation(animationSpring) { isPeeking = true }
                    try? await Task.sleep(for: Self.peekHold)
                    guard !Task.isCancelled, vm.notchState == .closed, isHovering else { return }
                }
                doOpen()
            }
        } else {
            hoverTask = Task {
                try? await Task.sleep(for: .milliseconds(100))
                guard !Task.isCancelled else { return }

                withAnimation(animationSpring) {
                    isHovering = false
                    isPeeking = false
                }

                if vm.notchState == .open && !vm.isPopoverActive && !SharingStateManager.shared.preventNotchClose {
                    vm.close()
                }
            }
        }
    }

    // Visor: the share-finished and battery-popover handlers both closed the
    // notch this way. ContentView is @MainActor, so its Tasks already are.
    private func closeSoonIfIdle() {
        hoverTask?.cancel()
        hoverTask = Task {
            try? await Task.sleep(for: .milliseconds(100))
            guard !Task.isCancelled,
                  vm.notchState == .open,
                  !isHovering,
                  !vm.isPopoverActive,
                  !SharingStateManager.shared.preventNotchClose else { return }
            vm.close()
        }
    }

    // MARK: - Gesture Handling

    private func handleDownGesture(translation: CGFloat, phase: NSEvent.Phase) {
        if phase == .ended { swipeCrossed = false }
        guard vm.notchState == .closed else { return }

        if phase == .ended {
            withAnimation(animationSpring) { gestureProgress = .zero }
            return
        }

        withAnimation(animationSpring) {
            gestureProgress = (translation / Defaults[.gestureSensitivity]) * 20
        }

        if translation > Defaults[.gestureSensitivity] {
            crossThreshold()
            withAnimation(animationSpring) {
                gestureProgress = .zero
            }
            doOpen()
        }
    }

    // Visor: fingers left is the next track and right the previous, as on
    // the iPhone's Dynamic Island. Only on the closed notch, so it never
    // fights the calendar or shelf scrolling sideways in the open one.
    private func handleSkipGesture(translation: CGFloat, phase: NSEvent.Phase, forward: Bool) {
        if phase == .ended {
            swipeSkipped = false
            return
        }
        guard vm.notchState == .closed, !swipeSkipped,
              musicManager.isPlaying || !musicManager.isPlayerIdle,
              translation > Defaults[.gestureSensitivity] / 2
        else { return }
        swipeSkipped = true
        if forward { musicManager.nextTrack() } else { musicManager.previousTrack() }
        if Defaults[.enableHaptics] {
            haptics.toggle()
        }
    }

    private func handleUpGesture(translation: CGFloat, phase: NSEvent.Phase) {
        if phase == .ended { swipeCrossed = false }
        guard vm.notchState == .open && !vm.isOverScrollingList else { return }

        withAnimation(animationSpring) {
            gestureProgress = (translation / Defaults[.gestureSensitivity]) * -20
        }

        if phase == .ended {
            withAnimation(animationSpring) {
                gestureProgress = .zero
            }
        }

        if translation > Defaults[.gestureSensitivity] {
            withAnimation(animationSpring) {
                isHovering = false
            }
            if !SharingStateManager.shared.preventNotchClose {
                gestureProgress = .zero
                vm.close()
            }
            // Visor: once per swipe. While a share sheet held the notch open,
            // this used to buzz on every scroll event past the threshold.
            crossThreshold()
        }
    }

    private func crossThreshold() {
        guard !swipeCrossed else { return }
        swipeCrossed = true
        if Defaults[.enableHaptics] {
            thresholdHaptic.toggle()
        }
    }
}

struct GeneralDropTargetDelegate: DropDelegate {
    @Binding var isTargeted: Bool

    func dropEntered(info: DropInfo) {
        isTargeted = true
    }

    func dropExited(info: DropInfo) {
        isTargeted = false
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        return DropProposal(operation: .cancel)
    }

    func performDrop(info: DropInfo) -> Bool {
        return false
    }
}
