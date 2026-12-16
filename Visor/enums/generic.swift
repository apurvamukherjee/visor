import Foundation
import Defaults

public enum NotchState {
    case closed
    case open
}

public enum NotchViews {
    case home
    case shelf
    case dev
    case cast
}

enum MirrorShapeEnum: String, Defaults.Serializable {
    case rectangle = "Rectangular"
    case circle = "Circular"
}

enum WindowHeightMode: String, Defaults.Serializable {
    case matchMenuBar = "Match menubar height"
    case matchRealNotchSize = "Match real notch height"
    case custom = "Custom height"
}

enum SliderColorEnum: String, CaseIterable, Defaults.Serializable {
    case white = "White"
    case albumArt = "Match album art"
    case accent = "Accent color"
}

/// One kind of line the hover peek can show.
enum PeekKind: String, CaseIterable, Defaults.Serializable {
    case timer, meeting, task, event, music

    var title: String {
        switch self {
        case .timer: String(localized: "Running timer")
        case .meeting: String(localized: "Next video call")
        case .task: String(localized: "Top task")
        case .event: String(localized: "Next event today")
        case .music: String(localized: "Now playing")
        }
    }

    var systemImage: String {
        switch self {
        case .timer: "timer"
        case .meeting: "video.fill"
        case .task: "checklist"
        case .event: "calendar"
        case .music: "music.note"
        }
    }
}
