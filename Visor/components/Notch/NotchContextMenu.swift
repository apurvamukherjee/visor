import Defaults
import SwiftUI

/// Right-click on the notch: quick switches, and Settings opened at the pane
/// for what's under the pointer.
struct NotchContextMenu: View {
    let view: NotchViews
    let isOpen: Bool
    @Default(.edgeGlow) private var edgeGlow

    var body: some View {
        Menu("Start Timer") {
            ForEach(TimerManager.presetMinutes, id: \.self) { minutes in
                Button("\(minutes) min") { TimerManager.shared.start(minutes: minutes) }
            }
        }
        if TimerManager.shared.isRunning {
            Button("Cancel Timer") { TimerManager.shared.cancel() }
        }
        Toggle("Edge Glow", isOn: $edgeGlow)
        Button("Capture a Task…") { QuickCapture.shared.requestFromMenu() }
        if !ShelfStateViewModel.shared.isEmpty {
            Button("Clear Shelf") { ShelfStateViewModel.shared.removeAll() }
        }
        Divider()
        if isOpen {
            switch view {
            case .home, .cast:
                settings("Media Settings…", pane: .media)
                settings("Calendar Settings…", pane: .calendar)
            case .shelf:
                settings("Shelf Settings…", pane: .shelf)
            case .dev:
                settings("Developer Settings…", pane: .developer)
            }
        }
        settings("Settings…", pane: nil)
    }

    private func settings(_ title: LocalizedStringKey, pane: SettingsTab?) -> some View {
        Button(title) {
            DispatchQueue.main.async { SettingsWindowController.shared.showWindow(pane: pane?.slug) }
        }
    }
}
