import Defaults
import SwiftUI

struct TabModel: Identifiable {
    let icon: String
    let label: LocalizedStringKey
    let view: NotchViews
    var id: NotchViews { view }
}

struct TabSelectionView: View {
    /// Narrower tabs, to leave the Join button room for its label.
    var compact = false
    @ObservedObject var coordinator = VisorViewCoordinator.shared
    @ObservedObject private var shelf = ShelfStateViewModel.shared
    @Default(.devTab) private var devTab
    @Default(.visorShelf) private var shelfEnabled
    @Default(.castPlayback) private var castPlayback
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace var animation

    private var tabs: [TabModel] {
        var tabs = [TabModel(icon: "house.fill", label: "Home", view: .home)]
        if shelfEnabled { tabs.append(TabModel(icon: "tray.fill", label: "Shelf", view: .shelf)) }
        if castPlayback { tabs.append(TabModel(icon: "hifispeaker.2.fill", label: "Playing On", view: .cast)) }
        if devTab { tabs.append(TabModel(icon: "chevron.left.forwardslash.chevron.right", label: "Dev", view: .dev)) }
        return tabs
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(tabs) { tab in
                // Visor: TabButton's label and selected parameters were unused;
                // its button is inline here.
                Button {
                    withAnimation(.smooth) {
                        coordinator.currentView = tab.view
                    }
                } label: {
                    icon(for: tab)
                        .padding(.horizontal, compact ? 9 : 15)
                        .contentShape(Capsule())
                }
                .buttonStyle(PlainButtonStyle())
                .frame(height: 26)
                .foregroundStyle(tab.view == coordinator.currentView ? .white : .gray)
                .background {
                    if tab.view == coordinator.currentView {
                        Capsule()
                            .fill(Color(nsColor: .secondarySystemFill))
                            .matchedGeometryEffect(id: "capsule", in: animation)
                    } else {
                        Capsule()
                            .fill(Color.clear)
                            .matchedGeometryEffect(id: "capsule", in: animation)
                            .hidden()
                    }
                }
                .help(Text(tab.label))
                .accessibilityLabel(tab.view == .shelf && shelf.items.count > 0
                    ? Text("Shelf, \(shelf.items.count) items") : Text(tab.label))
            }
        }
        .clipShape(Capsule())
    }

    // Visor: the shelf's count rides on its icon, and the tray bounces as each
    // item lands (a screenshot included), so it's seen without opening the tab.
    @ViewBuilder
    private func icon(for tab: TabModel) -> some View {
        let image = Image(systemName: tab.icon)
        if tab.view == .shelf {
            image
                .symbolEffect(.bounce, value: reduceMotion ? 0 : shelf.items.count)
                .overlay(alignment: .topTrailing) {
                    if shelf.items.count > 0 {
                        Text(shelf.items.count > 99 ? "99+" : "\(shelf.items.count)")
                            .font(.system(size: 9, weight: .bold).monospacedDigit())
                            .foregroundStyle(.white)
                            .padding(.horizontal, 4)
                            .frame(minWidth: 14, minHeight: 14)
                            .background(Capsule().fill(Color.effectiveAccent))
                            .offset(x: 10, y: -7)
                            .contentTransition(.numericText())
                            .animation(.smooth, value: shelf.items.count)
                            .transition(.scale.combined(with: .opacity))
                            .accessibilityHidden(true)
                    }
                }
        } else {
            image
        }
    }
}
