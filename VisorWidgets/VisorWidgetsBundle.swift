import SwiftUI
import WidgetKit

@main
struct VisorWidgetsBundle: WidgetBundle {
    var body: some Widget {
        AgentsWidget()
        DevWidget()
        ServersWidget()
    }
}
