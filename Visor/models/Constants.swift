import SwiftUI
import Defaults

let spacing: CGFloat = 16

enum CalendarSelectionState: Codable, Defaults.Serializable {
    case all
    case selected(Set<String>)
}

enum VisualizerStyle: String, CaseIterable, Identifiable, Defaults.Serializable {
    case bars = "Bars"
    case wave = "Wave"
    case dots = "Dots"
    case pet = "Pet"

    var id: String { rawValue }
}

enum HideNotchOption: String, Defaults.Serializable {
    case always
    case nowPlayingOnly
    case never
}

// Media controller types for selection in settings
enum MediaControllerType: String, CaseIterable, Identifiable, Defaults.Serializable {
    case nowPlaying = "Now Playing"
    case appleMusic = "Apple Music"
    case spotify = "Spotify"

    var id: String { self.rawValue }
}

// Sneak peek styles for selection in settings
enum SneakPeekStyle: String, CaseIterable, Identifiable, Defaults.Serializable {
    case standard = "Default"
    case inline = "Inline"

    var id: String { self.rawValue }
}

// Action to perform when Option (⌥) is held while pressing media keys
enum OptionKeyAction: String, CaseIterable, Identifiable, Defaults.Serializable {
    case openSettings = "Open System Settings"
    case showHUD = "Show HUD"
    case none = "No Action"

    var id: String { self.rawValue }
}

// Which media keys the HUD replacement takes over; the rest stay with macOS.
enum HUDControls: String, CaseIterable, Identifiable, Defaults.Serializable {
    case volume = "Volume"
    case brightness = "Brightness"
    case both = "Both"

    var id: String { self.rawValue }
}

// Which displays' notches show the album art, or the lyrics, in the words of
// System Settings › Displays.
enum MusicDisplays: String, CaseIterable, Identifiable, Defaults.Serializable {
    case both = "Both"
    case main = "Main display only"
    case extended = "Extended display only"

    var id: String { rawValue }

    /// The main display is the first screen, the one with the menu bar.
    @MainActor func includes(screenUUID: String?) -> Bool {
        guard self != .both, let screen = screenUUID.flatMap(NSScreen.screen(withUUID:)) else { return true }
        return (screen == NSScreen.screens.first) == (self == .main)
    }
}

// What the lock screen player shows. Clicking the cover steps to the other.
enum LockScreenLook: String, CaseIterable, Identifiable, Defaults.Serializable {
    case cover = "Cover"
    case lyrics = "Lyrics"

    var id: String { rawValue }

    var next: LockScreenLook { self == .cover ? .lyrics : .cover }
}

// How the lock screen lights the lyrics as they are sung.
enum LyricHighlight: String, CaseIterable, Identifiable, Defaults.Serializable {
    case line = "Line by line"
    case word = "Word by word"

    var id: String { rawValue }
}

// Where the edge glow shows while music plays.
enum EdgeGlowPlacement: String, CaseIterable, Identifiable, Defaults.Serializable {
    case everywhere = "Everywhere"
    case lockScreenOnly = "Lock screen only"
    case desktopOnly = "Desktop only"

    var id: String { rawValue }

    func shows(locked: Bool) -> Bool {
        switch self {
        case .everywhere: true
        case .lockScreenOnly: locked
        case .desktopOnly: !locked
        }
    }
}

// What sits behind the cover and the lyrics on the lock screen.
enum LockScreenBackdrop: String, CaseIterable, Identifiable, Defaults.Serializable {
    case wallpaper = "Wallpaper"
    case dim = "Dim"
    case cover = "Cover"
    case aura = "Aura"

    var id: String { rawValue }
}

extension Defaults.Keys {
    // MARK: General
    static let menubarIcon = Key<Bool>("menubarIcon", default: true)
    static let checkForUpdates = Key<Bool>("checkForUpdates", default: true)
    static let showOnAllDisplays = Key<Bool>("showOnAllDisplays", default: false)
    static let automaticallySwitchDisplay = Key<Bool>("automaticallySwitchDisplay", default: true)

    // MARK: Behavior
    static let minimumHoverDuration = Key<TimeInterval>("minimumHoverDuration", default: 0.3)
    static let enableHaptics = Key<Bool>("enableHaptics", default: true)
    static let openNotchOnHover = Key<Bool>("openNotchOnHover", default: true)
    static let hoverPeek = Key<Bool>("hoverPeek", default: false)
    static let notchHeightMode = Key<WindowHeightMode>(
        "notchHeightMode",
        default: WindowHeightMode.matchRealNotchSize
    )
    static let nonNotchHeightMode = Key<WindowHeightMode>(
        "nonNotchHeightMode",
        default: WindowHeightMode.matchMenuBar
    )
    static let nonNotchHeight = Key<CGFloat>("nonNotchHeight", default: 32)
    static let notchHeight = Key<CGFloat>("notchHeight", default: 32)
    static let showOnLockScreen = Key<Bool>("showOnLockScreen", default: false)
    // Visor: a padlock in the notch for a few seconds on lock and unlock.
    static let lockScreenAnimation = Key<Bool>("lockScreenAnimation", default: true)
    static let lockScreenWidgets = Key<Bool>("lockScreenWidgets", default: true)
    static let lockScreenLook = Key<LockScreenLook>("lockScreenLook", default: .cover)
    static let lockScreenLyricHighlight = Key<LyricHighlight>("lockScreenLyricHighlight", default: .line)
    static let lockScreenBackdrop = Key<LockScreenBackdrop>("lockScreenBackdrop", default: .cover)
    static let lockScreenLyricsAlbumColor = Key<Bool>("lockScreenLyricsAlbumColor", default: true)
    static let lockScreenKeepAwake = Key<Bool>("lockScreenKeepAwake", default: true)
    // Off by default: following the music needs the System Audio Recording permission.
    static let edgeGlow = Key<Bool>("edgeGlow", default: false)
    static let edgeGlowPlacement = Key<EdgeGlowPlacement>("edgeGlowPlacement", default: .everywhere)
    static let edgeGlowIntensity = Key<Double>("edgeGlowIntensity", default: 1)
    static let hideFromScreenRecording = Key<Bool>("hideFromScreenRecording", default: false)

    // MARK: Appearance
    static let showMirror = Key<Bool>("showMirror", default: false)
    static let showTimer = Key<Bool>("showTimer", default: true)
    /// A finished timer opens an alert out of the notch that rings until answered.
    static let timerAlert = Key<Bool>("timerAlert", default: false)
    static let showDownloadProgress = Key<Bool>("showDownloadProgress", default: true)
    // Visor: a turning model of AirPods, OnePlus Buds or a JBL soundbar as they connect.
    static let deviceConnectAnimation = Key<Bool>("deviceConnectAnimation", default: true)
    static let catchScreenshots = Key<Bool>("catchScreenshots", default: true)
    static let showPrivacyIndicators = Key<Bool>("showPrivacyIndicators", default: true)
    static let mirrorShape = Key<MirrorShapeEnum>("mirrorShape", default: MirrorShapeEnum.rectangle)
    static let settingsIconInNotch = Key<Bool>("settingsIconInNotch", default: true)
    static let lightingEffect = Key<Bool>("lightingEffect", default: true)
    // Visor: a spinning record in place of the cover in the open player.
    static let vinylMode = Key<Bool>("vinylMode", default: false)
    static let enableShadow = Key<Bool>("enableShadow", default: true)
    static let cornerRadiusScaling = Key<Bool>("cornerRadiusScaling", default: true)
    static let liquidGlass = Key<Bool>("liquidGlass", default: false)

    static let showNotHumanFace = Key<Bool>("showNotHumanFace", default: false)
    static let showCalendar = Key<Bool>("showCalendar", default: false)
    static let showTasks = Key<Bool>("showTasks", default: false)
    static let homePanel = Key<HomePanel>("homePanel", default: .calendar)
    static let showWeather = Key<Bool>("showWeather", default: false)
    static let meetingAlerts = Key<Bool>("meetingAlerts", default: true)
    /// Minutes before a call that Join appears, and how long into it it stays.
    static let meetingLead = Key<Int>("meetingLead", default: 2)
    static let meetingGrace = Key<Int>("meetingGrace", default: 5)
    static let hideCompletedReminders = Key<Bool>("hideCompletedReminders", default: true)
    static let sliderColor = Key<SliderColorEnum>(
        "sliderUseAlbumArtColor",
        default: SliderColorEnum.white
    )
    static let playerColorTinting = Key<Bool>("playerColorTinting", default: true)

    // MARK: Gestures
    static let enableGestures = Key<Bool>("enableGestures", default: true)
    static let closeGestureEnabled = Key<Bool>("closeGestureEnabled", default: true)
    static let swipeToSkip = Key<Bool>("swipeToSkip", default: true)
    static let gestureSensitivity = Key<CGFloat>("gestureSensitivity", default: 200.0)

    // MARK: Media playback
    static let coloredSpectrogram = Key<Bool>("coloredSpectrogram", default: true)
    // Beta features: off unless turned on in Settings › Appearance › Beta features.
    static let visualizerStyle = Key<VisualizerStyle>("visualizerStyle", default: .bars)
    static let shelfCopyText = Key<Bool>("shelfCopyText", default: false)
    static let enableSneakPeek = Key<Bool>("enableSneakPeek", default: false)
    static let sneakPeekStyles = Key<SneakPeekStyle>("sneakPeekStyles", default: .standard)
    static let waitInterval = Key<Double>("waitInterval", default: 3)
    static let enableLyrics = Key<Bool>("enableLyrics", default: false)
    static let musicDisplays = Key<MusicDisplays>("musicDisplays", default: .both)
    static let lyricsDisplays = Key<MusicDisplays>("lyricsDisplays", default: .both)
    static let musicControlSlots = Key<[MusicControlButton]>(
        "musicControlSlots",
        default: MusicControlButton.defaultLayout
    )

    // MARK: Battery
    static let showPowerStatusNotifications = Key<Bool>("showPowerStatusNotifications", default: true)
    static let showBatteryIndicator = Key<Bool>("showBatteryIndicator", default: true)
    static let showBatteryPercentage = Key<Bool>("showBatteryPercentage", default: true)
    static let showPowerStatusIcons = Key<Bool>("showPowerStatusIcons", default: true)

    // MARK: HUD
    static let hudReplacement = Key<Bool>("hudReplacement", default: false)
    // Visor: brightness steps aren't as smooth as the native HUD, so volume only by default.
    static let hudControls = Key<HUDControls>("hudControls", default: .volume)
    static let inlineHUD = Key<Bool>("inlineHUD", default: false)
    static let enableGradient = Key<Bool>("enableGradient", default: false)
    static let systemEventIndicatorShadow = Key<Bool>("systemEventIndicatorShadow", default: false)
    static let systemEventIndicatorUseAccent = Key<Bool>("systemEventIndicatorUseAccent", default: false)
    static let showOpenNotchHUD = Key<Bool>("showOpenNotchHUD", default: true)
    static let showOpenNotchHUDPercentage = Key<Bool>("showOpenNotchHUDPercentage", default: true)
    static let showClosedNotchHUDPercentage = Key<Bool>("showClosedNotchHUDPercentage", default: false)
    // Option key modifier behaviour for media keys
    static let optionKeyAction = Key<OptionKeyAction>("optionKeyAction", default: OptionKeyAction.openSettings)

    // MARK: Shelf
    static let visorShelf = Key<Bool>("visorShelf", default: true)
    static let openShelfByDefault = Key<Bool>("openShelfByDefault", default: true)
    static let quickShareProvider = Key<String>("quickShareProvider", default: QuickShareProvider.defaultProvider.id)
    static let copyOnDrag = Key<Bool>("copyOnDrag", default: false)
    static let autoRemoveShelfItems = Key<Bool>("autoRemoveShelfItems", default: false)
    static let expandedDragDetection = Key<Bool>("expandedDragDetection", default: true)
    /// Keep the last things copied on the shelf's Clipboard side. Off by default.
    static let clipboardHistory = Key<Bool>("clipboardHistory", default: false)

    // MARK: Calendar
    static let calendarSelectionState = Key<CalendarSelectionState>("calendarSelectionState", default: .all)
    static let hideAllDayEvents = Key<Bool>("hideAllDayEvents", default: false)
    static let showFullEventTitles = Key<Bool>("showFullEventTitles", default: false)
    static let autoScrollToNextEvent = Key<Bool>("autoScrollToNextEvent", default: true)

    // MARK: Tasks
    static let todos = Key<[TodoItem]>("todos", default: [])
    static let taskAlerts = Key<Bool>("taskAlerts", default: true)
    static let taskAlertLead = Key<Int>("taskAlertLead", default: 15)
    static let syncReminders = Key<Bool>("syncReminders", default: false)
    /// The "Visor" list in Reminders. Stored by ID so renaming the list keeps the link.
    static let remindersListID = Key<String?>("remindersListID", default: nil)

    /// Pause the music while a call has the microphone.
    static let callPause = Key<CallPause>("callPause", default: .calls)

    /// Quick capture attaches the browser's page; macOS asks once per browser.
    static let captureBrowserPage = Key<Bool>("captureBrowserPage", default: true)

    /// What the hover peek shows, first to last.
    static let peekOrder = Key<[PeekKind]>("peekOrder", default: PeekKind.allCases)
    static let peekSecondLine = Key<Bool>("peekSecondLine", default: true)

    /// The version whose notes were last shown, for What's New.
    static let lastSeenVersion = Key<String?>("lastSeenVersion", default: nil)

    // MARK: Developer
    /// The Dev tab: agents, builds sent with the `visor` tool, and local servers.
    static let devTab = Key<Bool>("devTab", default: false)
    /// Claude Code's permission prompts answered in the notch (the PermissionRequest hook is installed).
    static let agentCockpit = Key<Bool>("agentCockpit", default: false)
    /// Seconds a prompt waits in the notch before Claude Code asks in the terminal.
    static let cockpitWait = Key<Int>("cockpitWait", default: 60)

    // MARK: Fullscreen Media Detection
    static let hideNotchOption = Key<HideNotchOption>("hideNotchOption", default: .nowPlayingOnly)

    // MARK: Media Controller
    static let mediaController = Key<MediaControllerType>("mediaController", default: .nowPlaying)
    /// Show what a Chromecast or Google Cast speaker plays when the Mac isn't playing.
    static let castPlayback = Key<Bool>("castPlayback", default: true)
    /// Seek while the timeline is dragged, not only when it is let go.
    static let shareDeviceStatus = Key<Bool>("shareDeviceStatus", default: false)
    static let liveScrubbing = Key<Bool>("liveScrubbing", default: true)

    // MARK: Advanced Settings
    static let useCustomAccentColor = Key<Bool>("useCustomAccentColor", default: false)
    static let customAccentColorData = Key<Data?>("customAccentColorData", default: nil)
    // Show or hide the title bar
    static let hideTitleBar = Key<Bool>("hideTitleBar", default: true)
}
