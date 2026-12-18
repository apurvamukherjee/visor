import SwiftUI

/// One row Settings search can find, scroll to and light up. The row carries
/// `.settingAnchor(id)`; scripts/check-settings-index.swift fails CI when an
/// entry's id or title no longer appears in its pane, so the two can't drift.
struct SettingEntry: Identifiable, Hashable {
    let id: String
    let title: String
    let pane: SettingsTab
    var keywords: String = ""
}

enum SettingsIndex {
    static let entries: [SettingEntry] = [
        SettingEntry(id: "showOnAllDisplays", title: "Show on all displays", pane: .general),
        SettingEntry(id: "automaticallySwitchDisplay", title: "Automatically switch displays", pane: .general),
        SettingEntry(id: "nonNotchHeightMode", title: "Notch height on non-notch displays", pane: .general),
        SettingEntry(id: "enableGestures", title: "Enable gestures", pane: .general),
        SettingEntry(id: "closeGestureEnabled", title: "Close gesture", pane: .general),
        SettingEntry(id: "swipeToSkip", title: "Swipe sideways to change track", pane: .general, keywords: "swipe skip track gesture"),
        SettingEntry(id: "openNotchOnHover", title: "Open notch on hover", pane: .general),
        SettingEntry(id: "enableHaptics", title: "Enable haptic feedback", pane: .general),
        SettingEntry(id: "hoverPeek", title: "Peek before opening", pane: .general, keywords: "peek hover line"),
        SettingEntry(id: "settingsIconInNotch", title: "Show settings icon in notch", pane: .appearance),
        SettingEntry(id: "liquidGlass", title: "Liquid Glass when open", pane: .appearance, keywords: "glass macos 26"),
        SettingEntry(id: "coloredSpectrogram", title: "Colored spectrogram", pane: .appearance),
        SettingEntry(id: "lightingEffect", title: "Enable blur effect behind album art", pane: .appearance),
        SettingEntry(id: "vinylMode", title: "Vinyl mode", pane: .appearance),
        SettingEntry(id: "sliderColor", title: "Slider color", pane: .appearance),
        SettingEntry(id: "showTimer", title: "Show timer button", pane: .appearance),
        SettingEntry(id: "timerAlert", title: "Alert when a timer ends", pane: .appearance),
        SettingEntry(id: "showDownloadProgress", title: "Show download progress", pane: .appearance),
        SettingEntry(id: "deviceConnectAnimation", title: "Show audio devices connecting", pane: .appearance),
        SettingEntry(id: "catchScreenshots", title: "Catch screenshots in the shelf", pane: .appearance, keywords: "screenshots shelf"),
        SettingEntry(id: "showPrivacyIndicators", title: "Show camera and microphone indicators", pane: .appearance, keywords: "privacy mic camera dots"),
        SettingEntry(id: "showMirror", title: "Enable mirror", pane: .appearance),
        SettingEntry(id: "mirrorShape", title: "Mirror shape", pane: .appearance),
        SettingEntry(id: "showNotHumanFace", title: "Show cool face animation while inactive", pane: .appearance),
        SettingEntry(id: "shelfCopyText", title: "Copy text from shelf images", pane: .appearance),
        SettingEntry(id: "mediaController", title: "Music Source", pane: .media, keywords: "spotify apple music now playing source"),
        SettingEntry(id: "castPlayback", title: "Show music playing on Chromecast and Google Cast speakers", pane: .media),
        SettingEntry(id: "shareDeviceStatus", title: "Share this Mac's status with my other Visor devices", pane: .devices, keywords: "devices network wifi pc laptop status share"),
        SettingEntry(id: "liveScrubbing", title: "Play from where you drag the timeline", pane: .media, keywords: "scrub seek timeline drag position skip"),
        SettingEntry(id: "callPause", title: "Pause music when the mic is on", pane: .media, keywords: "calls microphone zoom meeting pause music resume"),
        SettingEntry(id: "sneakPeekStyles", title: "Sneak Peek Style", pane: .media),
        SettingEntry(id: "enableLyrics", title: "Show lyrics below artist name", pane: .media, keywords: "lyrics"),
        SettingEntry(id: "musicDisplays", title: "Show album art on", pane: .media, keywords: "display monitor external extended main cover"),
        SettingEntry(id: "lyricsDisplays", title: "Show lyrics on", pane: .media, keywords: "display monitor external extended main lyrics"),
        SettingEntry(id: "lockScreenWidgets", title: "Now Playing and timer on the lock screen", pane: .lockScreen),
        SettingEntry(id: "look", title: "Look", pane: .lockScreen, keywords: "lock screen player style record cover lyrics"),
        SettingEntry(id: "backdrop", title: "Background", pane: .lockScreen, keywords: "lock screen wallpaper blur aura"),
        SettingEntry(id: "highlight", title: "Light up", pane: .lockScreen, keywords: "lyrics word line"),
        SettingEntry(id: "lockScreenLyricsAlbumColor", title: "Color the words from the album cover", pane: .lockScreen),
        SettingEntry(id: "lockScreenKeepAwake", title: "Keep the screen awake while lyrics play", pane: .lockScreen),
        SettingEntry(id: "edgeGlow", title: "Glow around the screen edge while music plays", pane: .lockScreen, keywords: "edge glow light border beat"),
        SettingEntry(id: "placement", title: "Show", pane: .lockScreen, keywords: "edge glow where lock screen desktop"),
        SettingEntry(id: "showCalendar", title: "Show calendar", pane: .calendar),
        SettingEntry(id: "hideCompletedReminders", title: "Hide completed reminders", pane: .calendar),
        SettingEntry(id: "hideAllDayEvents", title: "Hide all-day events", pane: .calendar),
        SettingEntry(id: "autoScrollToNextEvent", title: "Auto-scroll to next event", pane: .calendar),
        SettingEntry(id: "showFullEventTitles", title: "Always show full event titles", pane: .calendar),
        SettingEntry(id: "meetingAlerts", title: "Join button before video calls", pane: .calendar),
        SettingEntry(id: "meetingLead", title: "Show it", pane: .calendar, keywords: "join button minutes before call zoom meet teams"),
        SettingEntry(id: "meetingGrace", title: "Keep it", pane: .calendar, keywords: "join button minutes into call"),
        SettingEntry(id: "showWeather", title: "Show weather", pane: .calendar),
        SettingEntry(id: "showTasks", title: "Show tasks", pane: .calendar),
        SettingEntry(id: "taskAlerts", title: "Deadline alerts", pane: .calendar),
        SettingEntry(id: "taskAlertLead", title: "Alert before the deadline", pane: .calendar),
        SettingEntry(id: "hudControls", title: "Controls", pane: .huds, keywords: "hud volume brightness backlight"),
        SettingEntry(id: "optionKeyAction", title: "Option key behaviour", pane: .huds),
        SettingEntry(id: "enableGradient", title: "Progress bar style", pane: .huds),
        SettingEntry(id: "systemEventIndicatorShadow", title: "Enable glowing effect", pane: .huds),
        SettingEntry(id: "systemEventIndicatorUseAccent", title: "Tint progress bar with accent color", pane: .huds),
        SettingEntry(id: "showOpenNotchHUD", title: "Show HUD in open notch", pane: .huds),
        SettingEntry(id: "showOpenNotchHUDPercentage", title: "Show percentage", pane: .huds, keywords: "open notch hud volume brightness"),
        SettingEntry(id: "inlineHUD", title: "HUD style", pane: .huds, keywords: "hud inline classic"),
        SettingEntry(id: "showClosedNotchHUDPercentage", title: "Show percentage", pane: .huds, keywords: "closed notch hud volume brightness"),
        SettingEntry(id: "showBatteryIndicator", title: "Show battery indicator", pane: .battery),
        SettingEntry(id: "showPowerStatusNotifications", title: "Show power status notifications", pane: .battery),
        SettingEntry(id: "showBatteryPercentage", title: "Show battery percentage", pane: .battery),
        SettingEntry(id: "showPowerStatusIcons", title: "Show power status icons", pane: .battery),
        SettingEntry(id: "visorShelf", title: "Enable shelf", pane: .shelf),
        SettingEntry(id: "clipboardHistory", title: "Keep clipboard history", pane: .shelf, keywords: "clipboard copy paste history snippets code"),
        SettingEntry(id: "openShelfByDefault", title: "Open shelf by default if items are present", pane: .shelf),
        SettingEntry(id: "expandedDragDetection", title: "Expanded drag detection area", pane: .shelf),
        SettingEntry(id: "copyOnDrag", title: "Copy items on drag", pane: .shelf),
        SettingEntry(id: "autoRemoveShelfItems", title: "Remove from shelf after dragging", pane: .shelf),
        SettingEntry(id: "quickShareProvider", title: "Quick Share Service", pane: .shelf),
        SettingEntry(id: "captureBrowserPage", title: "Bring the browser's page along", pane: .shortcuts, keywords: "capture task browser url safari chrome"),
        SettingEntry(id: "devTab", title: "Dev tab in the notch", pane: .developer, keywords: "developer dev tab agents claude codex servers ports localhost"),
        SettingEntry(id: "agentCockpit", title: "Answer Claude Code's permission prompts in the notch", pane: .developer,
                     keywords: "cockpit claude permission allow deny approve tool bash hook agent"),
        SettingEntry(id: "cockpitWait", title: "Hand back to the terminal after", pane: .developer,
                     keywords: "cockpit claude permission wait timeout terminal"),
        SettingEntry(id: "shellHook", title: "Show long-running commands in the notch", pane: .developer,
                     keywords: "terminal shell zsh command visor run build long"),
        SettingEntry(id: "useCustomAccentColor", title: "Accent color", pane: .advanced, keywords: "accent color tint"),
        SettingEntry(id: "enableShadow", title: "Enable window shadow", pane: .advanced),
        SettingEntry(id: "cornerRadiusScaling", title: "Corner radius scaling", pane: .advanced),
        SettingEntry(id: "hideTitleBar", title: "Hide title bar", pane: .advanced),
        SettingEntry(id: "showOnLockScreen", title: "Show notch on lock screen", pane: .advanced),
        SettingEntry(id: "lockScreenAnimation", title: "Lock and unlock animation", pane: .advanced),
        SettingEntry(id: "hideFromScreenRecording", title: "Hide from screen recording", pane: .advanced),
        SettingEntry(id: "checkForUpdates", title: "Check for updates automatically", pane: .about, keywords: "update version github"),
        SettingEntry(id: "peekSecondLine", title: "Show a second line", pane: .general, keywords: "peek order second line"),
    ]

    /// Rows whose title or keywords hold every word typed.
    static func search(_ query: String) -> [SettingEntry] {
        let words = query.lowercased().split(separator: " ").map(String.init)
        guard !words.isEmpty else { return [] }
        return entries.filter { entry in
            let haystack = (entry.title + " " + entry.keywords + " " + entry.pane.rawValue).lowercased()
            return words.allSatisfy(haystack.contains)
        }
    }
}

extension View {
    /// Marks a settings row so search and `visor://settings/<pane>#<id>` can
    /// scroll to it; it glows for a moment when it's the destination.
    func settingAnchor(_ id: String) -> some View {
        modifier(SettingAnchor(id: id))
    }
}

private struct SettingAnchor: ViewModifier {
    let id: String
    @ObservedObject private var router = SettingsRouter.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var lit = false

    func body(content: Content) -> some View {
        content
            .id(id)
            .background {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(Color.effectiveAccent.opacity(lit ? 0.22 : 0))
                    .padding(-6)
            }
            .onReceive(router.$destination) { destination in
                guard destination?.anchor == id else { return }
                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.25)) { lit = true }
                Task {
                    try? await Task.sleep(for: .seconds(1.2))
                    withAnimation(reduceMotion ? nil : .easeIn(duration: 0.6)) { lit = false }
                }
            }
    }
}
