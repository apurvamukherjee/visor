import Defaults
import SwiftUI

struct VisorHeader: View {
    @EnvironmentObject var vm: VisorViewModel
    @ObservedObject var batteryModel = BatteryStatusViewModel.shared
    @ObservedObject var coordinator = VisorViewCoordinator.shared
    @StateObject var tvm = ShelfStateViewModel.shared
    @ObservedObject var timer = TimerManager.shared
    @ObservedObject var meetings = MeetingMonitor.shared
    @State private var isChoosingTimer = false
    @Default(.liquidGlass) private var liquidGlass
    @Default(.showCalendar) private var showCalendar
    @Default(.showTasks) private var showTasks
    @Default(.homePanel) private var homePanel
    @Default(.devTab) private var devTab
    var body: some View {
        HStack(spacing: 0) {
            HStack {
                if ((!tvm.isEmpty || coordinator.alwaysShowTabs) && Defaults[.visorShelf]) || devTab {
                    TabSelectionView(compact: vm.notchState == .open && meetings.active != nil)
                }
                if vm.notchState == .open && showCalendar && showTasks {
                    headerButton(systemImage: homePanel == .calendar ? "checklist" : "calendar") {
                        withAnimation(.smooth) {
                            homePanel = homePanel == .calendar ? .tasks : .calendar
                        }
                    }
                    .help(homePanel == .calendar ? "Show tasks" : "Show calendar")
                }
                // Visor: Join gets the empty leading half with the meeting's
                // name; beside the trailing controls it crowded the battery.
                if vm.notchState == .open, let meeting = meetings.active {
                    joinButton(meeting)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .opacity(vm.notchState == .closed ? 0 : 1)
            .zIndex(2)

            if vm.notchState == .open {
                Rectangle()
                    .fill(NSScreen.screen(withUUID: coordinator.selectedScreenUUID)?.safeAreaInsets.top ?? 0 > 0 ? .black : .clear)
                    .frame(width: vm.closedNotchSize.width)
                    .mask {
                        NotchShape()
                    }
            }

            HStack(spacing: 4) {
                if vm.notchState == .open {
                    if isHUDType(coordinator.sneakPeek.type) && coordinator.sneakPeek.show && Defaults[.showOpenNotchHUD] {
                        OpenNotchHUD(type: $coordinator.sneakPeek.type, value: $coordinator.sneakPeek.value)
                            .transition(.scale(scale: 0.8).combined(with: .opacity))
                    } else if isChoosingTimer {
                        timerPresets
                    } else {
                        if Defaults[.showTimer] || timer.isAlerting {
                            timerControl
                        }
                        if Defaults[.showMirror] {
                            headerButton(systemImage: "web.camera") {
                                vm.toggleCameraPreview()
                            }
                        }
                        if Defaults[.settingsIconInNotch] {
                            headerButton(systemImage: "gear") {
                                DispatchQueue.main.async {
                                    SettingsWindowController.shared.showWindow()
                                }
                            }
                        }
                        if Defaults[.showBatteryIndicator] {
                            VisorBatteryView(
                                batteryWidth: 30,
                                isCharging: batteryModel.isCharging,
                                isInLowPowerMode: batteryModel.isInLowPowerMode,
                                isPluggedIn: batteryModel.isPluggedIn,
                                levelBattery: batteryModel.levelBattery,
                                maxCapacity: batteryModel.maxCapacity,
                                timeToFullCharge: batteryModel.timeToFullCharge,
                                isForNotification: false
                            )
                        }
                    }
                }
            }
            .font(.system(.headline, design: .rounded))
            .animation(.smooth, value: timer.isAlerting)
            .frame(maxWidth: .infinity, alignment: .trailing)
            .opacity(vm.notchState == .closed ? 0 : 1)
            .zIndex(2)
        }
        .foregroundColor(.gray)
    }

    // Visor: a running timer shows its countdown; tapping it cancels.
    @ViewBuilder
    private var timerControl: some View {
        if timer.isAlerting {
            TimerAlertView(compact: true)
                .padding(.leading, 10)
                .padding(.trailing, 2)
                .frame(height: 30)
                .background(Capsule().fill(.orange.opacity(0.2)))
                .transition(.scale(scale: 0.85).combined(with: .opacity))
        } else if let start = timer.startDate, let end = timer.endDate {
            Button {
                timer.cancel()
            } label: {
                HStack(spacing: 4) {
                    Text(timerInterval: start...end, countsDown: true)
                        .monospacedDigit()
                        .lineLimit(1)
                    Image(systemName: "xmark")
                        .imageScale(.small)
                }
                .fixedSize()
                .font(.system(.callout, weight: .semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 10)
                .frame(height: 30)
                .background(Capsule().fill(Color.effectiveAccentBackground))
            }
            .buttonStyle(PlainButtonStyle())
            .help("Cancel timer")
        } else {
            headerButton(systemImage: "timer") {
                withAnimation(.smooth) { isChoosingTimer = true }
            }
        }
    }

    private func joinButton(_ meeting: EventModel) -> some View {
        let provider = meeting.meetingURL.flatMap(MeetingLink.provider)
        let join = provider.map { "Join \($0)" } ?? String(localized: "Join")
        return Button {
            meetings.join()
        } label: {
            // Visor: the tabs leave little room beside the notch, so the label
            // sheds the countdown, then the provider, rather than vanishing.
            ViewThatFits(in: .horizontal) {
                joinPill {
                    Text(join)
                    if !meetings.hasStarted, meeting.start > Date() {
                        Text(timerInterval: Date()...meeting.start, countsDown: true)
                            .monospacedDigit()
                            .opacity(0.8)
                            .fixedSize()
                    } else {
                        Text(meeting.title)
                            .fontWeight(.medium)
                            .opacity(0.8)
                            .lineLimit(1)
                    }
                }
                joinPill { Text(join) }
                joinPill { Text("Join") }
                joinPill { EmptyView() }
            }
        }
        .buttonStyle(PlainButtonStyle())
        .help("Join \(meeting.title)")
        .accessibilityLabel(meetings.hasStarted ? "Join \(meeting.title)" : "Join \(meeting.title), starting soon")
        .transition(.opacity)
    }

    private func joinPill(@ViewBuilder _ text: () -> some View) -> some View {
        HStack(spacing: 5) {
            Image(systemName: "video.fill")
                .symbolEffect(.bounce, value: meetings.hasStarted)
            text()
        }
        .lineLimit(1)
        .fixedSize()
        .font(.system(.callout, weight: .semibold))
        .foregroundStyle(.white)
        .padding(.horizontal, 10)
        .frame(height: 26)
        .background(Capsule().fill(Color.effectiveAccent))
    }

    private var timerPresets: some View {
        HStack(spacing: 4) {
            ForEach(TimerManager.presetMinutes, id: \.self) { minutes in
                Button {
                    timer.start(minutes: minutes)
                    withAnimation(.smooth) { isChoosingTimer = false }
                } label: {
                    Text("\(minutes)")
                        .font(.system(.callout, weight: .semibold).monospacedDigit())
                        .foregroundStyle(.white)
                        .frame(width: 28, height: 26)
                        .background(Capsule().fill(Color(nsColor: .secondarySystemFill)))
                }
                .buttonStyle(PlainButtonStyle())
                .help("\(minutes) min")
            }
            headerButton(systemImage: "xmark") {
                withAnimation(.smooth) { isChoosingTimer = false }
            }
        }
        .transition(.opacity)
    }

    // Visor: the mirror and settings buttons were two copies of this.
    // The highlight sits between the disc and the icon, so it lights the disc
    // rather than greying the icon.
    private func headerButton(systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .foregroundColor(.white)
                .imageScale(.medium)
                .frame(width: 30, height: 30)
                .hoverHighlight(Capsule())
                .background { Capsule().fill(Color.notchControlFill(glass: liquidGlass)) }
                .contentShape(Capsule())
        }
        .buttonStyle(PressableButtonStyle())
    }

    func isHUDType(_ type: SneakContentType) -> Bool {
        switch type {
        case .volume, .brightness, .backlight:
            return true
        default:
            return false
        }
    }
}
