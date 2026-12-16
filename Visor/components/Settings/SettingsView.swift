//
//  SettingsView.swift
//  
//

import AVFoundation
import Defaults
import EventKit
import KeyboardShortcuts
import SwiftUI

enum SettingsTab: String, CaseIterable, Identifiable {
    case general = "General"
    case appearance = "Appearance"
    case media = "Media"
    case lockScreen = "Lock Screen"
    case calendar = "Calendar"
    case huds = "HUDs"
    case battery = "Battery"
    case shelf = "Shelf"
    case devices = "Devices"
    case shortcuts = "Shortcuts"
    case developer = "Developer"
    case advanced = "Advanced"
    case about = "About"

    var id: Self { self }

    /// The name in `visor://settings/<slug>`.
    var slug: String { String(describing: self).lowercased() }

    var systemImage: String {
        switch self {
        case .general: "gear"
        case .appearance: "eye"
        case .media: "play.laptopcomputer"
        case .lockScreen: "lock.fill"
        case .calendar: "calendar"
        case .huds: "dial.medium.fill"
        case .battery: "battery.100.bolt"
        case .shelf: "books.vertical"
        case .devices: "laptopcomputer.and.iphone"
        case .shortcuts: "keyboard"
        case .developer: "chevron.left.forwardslash.chevron.right"
        case .advanced: "gearshape.2"
        case .about: "info.circle"
        }
    }

    // Visor: what each pane holds, for the sidebar search: its rows from the
    // index, plus words for what isn't a row (shortcut recorders, the CLI).
    var keywords: String {
        let extra = switch self {
        case .shortcuts: "keyboard hotkey shortcut sneak peek toggle capture task"
        case .developer: "cli command line terminal visor run agent claude codex hooks"
        case .about: "version updates github"
        default: ""
        }
        return (SettingsIndex.entries.filter { $0.pane == self }.map { $0.title + " " + $0.keywords } + [extra])
            .joined(separator: " ").lowercased()
    }

    @ViewBuilder var content: some View {
        switch self {
        case .general: GeneralSettings()
        case .appearance: Appearance()
        case .media: Media()
        case .lockScreen: LockScreenSettings()
        case .calendar: CalendarSettings()
        case .huds: HUD()
        case .battery: Charge()
        case .shelf: Shelf()
        case .devices: DevicesSettings()
        case .shortcuts: Shortcuts()
        case .developer: DeveloperSettings()
        case .advanced: Advanced()
        case .about: About()
        }
    }
}

struct SettingsView: View {
    @State private var selectedTab: SettingsTab = .general
    @State private var search = ""
    @ObservedObject private var router = SettingsRouter.shared
    // Visor: these re-render the tint in place. Re-keying the view with .id used to
    // rebuild the ColorPicker on every change, which cut it off from the colour panel.
    @Default(.useCustomAccentColor) private var useCustomAccentColor
    @Default(.customAccentColorData) private var customAccentColorData

    var body: some View {
        NavigationSplitView {
            List(selection: $selectedTab) {
                ForEach(matchingTabs) { tab in
                    NavigationLink(value: tab) {
                        Label(tab.rawValue, systemImage: tab.systemImage)
                    }
                }
                let rows = SettingsIndex.search(search)
                if !rows.isEmpty {
                    Section("Settings") {
                        ForEach(rows) { row in
                            Button {
                                router.go(pane: row.pane.slug, anchor: row.id)
                            } label: {
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(row.title).lineLimit(1)
                                    Text(row.pane.rawValue).font(.caption).foregroundStyle(.secondary)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .listStyle(SidebarListStyle())
            .searchable(text: $search, placement: .sidebar, prompt: "Search")
            .onChange(of: search) {
                if let first = matchingTabs.first, !matchingTabs.contains(selectedTab) {
                    selectedTab = first
                }
            }
            .toolbar(removing: .sidebarToggle)
            .navigationSplitViewColumnWidth(200)
            .onReceive(router.$destination) { destination in
                guard let destination, let tab = SettingsTab.allCases.first(where: { $0.slug == destination.pane }) else { return }
                search = ""
                selectedTab = tab
            }
        } detail: {
            ScrollViewReader { proxy in
                selectedTab.content
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .onReceive(router.$destination) { destination in
                        guard let anchor = destination?.anchor else { return }
                        // After the pane swaps in, so the row exists to scroll to.
                        Task {
                            try? await Task.sleep(for: .milliseconds(150))
                            withAnimation(.smooth) { proxy.scrollTo(anchor, anchor: .center) }
                        }
                    }
            }
        }
        .navigationSplitViewStyle(.balanced)
        .toolbar(removing: .sidebarToggle)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("")
                    .frame(width: 0, height: 0)
                    .accessibilityHidden(true)
            }
        }
        .formStyle(.grouped)
        .frame(width: 700)
        .background(Color(NSColor.windowBackgroundColor))
        .tint(.effectiveAccent)
    }

    private var matchingTabs: [SettingsTab] {
        let query = search.trimmingCharacters(in: .whitespaces).lowercased()
        guard !query.isEmpty else { return SettingsTab.allCases }
        return SettingsTab.allCases.filter {
            $0.rawValue.lowercased().contains(query) || $0.keywords.contains(query)
        }
    }
}

func lighterColor(from nsColor: NSColor, amount: CGFloat = 0.14) -> Color {
    let srgb = nsColor.usingColorSpace(.sRGB) ?? nsColor
    var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
    srgb.getRed(&r, green: &g, blue: &b, alpha: &a)

    func lighten(_ c: CGFloat) -> CGFloat {
        let increased = c + (1.0 - c) * amount
        return min(max(increased, 0), 1)
    }

    let nr = lighten(r)
    let ng = lighten(g)
    let nb = lighten(b)

    return Color(red: Double(nr), green: Double(ng), blue: Double(nb), opacity: Double(a))
}

func customBadge(text: String) -> some View {
    Text(text)
        .foregroundStyle(.secondary)
        .font(.footnote.bold())
        .padding(.vertical, 3)
        .padding(.horizontal, 6)
        .background(Color(nsColor: .secondarySystemFill))
        .clipShape(.capsule)
}
