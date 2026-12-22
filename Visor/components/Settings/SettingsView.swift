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

    var color: Color {
        switch self {
        case .general: .gray
        case .appearance: .purple
        case .media: .pink
        case .lockScreen: .indigo
        case .calendar: .red
        case .huds: .orange
        case .battery: .green
        case .shelf: .yellow
        case .devices: .blue
        case .shortcuts: .teal
        case .developer: .cyan
        case .advanced: .brown
        case .about: .mint
        }
    }

    /// Through the strings catalog, which has the pane names translated.
    var title: LocalizedStringKey { LocalizedStringKey(rawValue) }

    /// One line under the pane's title: what lives there.
    var subtitle: String {
        switch self {
        case .general: "Where the notch lives, how big it is and how it opens."
        case .appearance: "The little touches: glass, colours, the mirror and the face."
        case .media: "What's playing, where it comes from, and the controls you get."
        case .lockScreen: "Music, lyrics and a glow while your Mac is locked."
        case .calendar: "Your day and your tasks, right under the notch."
        case .huds: "Volume and brightness, done the Visor way."
        case .battery: "Charging, and the moments worth telling you about."
        case .shelf: "A pocket for files, links and screenshots."
        case .devices: "Your other Macs, and what they're playing."
        case .shortcuts: "Keys that get you there faster."
        case .developer: "The visor tool, and the coding agents it talks to."
        case .advanced: "Accent colour and window behaviour. For tinkerers."
        case .about: "Who made this, and what's new."
        }
    }

    enum Group: String, CaseIterable {
        case notch = "Notch"
        case features = "Features"
        case more = "More"
    }

    var group: Group {
        switch self {
        case .general, .appearance: .notch
        case .media, .lockScreen, .calendar, .huds, .battery, .shelf, .devices: .features
        case .shortcuts, .developer, .advanced, .about: .more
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
            VStack(spacing: 0) {
            List(selection: $selectedTab) {
                ForEach(SettingsTab.Group.allCases, id: \.self) { group in
                    // About is the footer, which stays in view.
                    let tabs = matchingTabs.filter { $0.group == group && $0 != .about }
                    if !tabs.isEmpty {
                        Section(group.rawValue) {
                            ForEach(tabs) { tab in
                                NavigationLink(value: tab) {
                                    Label { Text(tab.title) } icon: { SettingsIcon(tab: tab) }
                                }
                            }
                        }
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
                Button { selectedTab = .about } label: {
                    HStack(spacing: 9) {
                        Image(nsImage: NSApp.applicationIconImage)
                            .resizable()
                            .frame(width: 28, height: 28)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(verbatim: "Visor \(WhatsNew.version)").font(.callout.weight(.semibold))
                            Text("By Apurva").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 7)
                    .background(selectedTab == .about ? AnyShapeStyle(.quaternary) : AnyShapeStyle(.clear),
                                in: .rect(cornerRadius: 8, style: .continuous))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 10)
                .padding(.bottom, 10)
                .help("About Visor")
            }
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
                VStack(spacing: 0) {
                    // About opens on its own, bigger title.
                    if selectedTab != .about { PaneHeader(tab: selectedTab) }
                    selectedTab.content
                        .scrollContentBackground(.hidden)
                }
                // Developer and Devices set none, and the last pane's title stayed up.
                .navigationTitle(selectedTab.title)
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

/// A pane's symbol on its colour, the way System Settings draws its sidebar.
struct SettingsIcon: View {
    let tab: SettingsTab
    var size: CGFloat = 20

    var body: some View {
        Image(systemName: tab.systemImage)
            .font(.system(size: size * 0.52, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(tab.color.gradient, in: .rect(cornerRadius: size * 0.27, style: .continuous))
    }
}

private struct PaneHeader: View {
    let tab: SettingsTab

    var body: some View {
        HStack(spacing: 12) {
            SettingsIcon(tab: tab, size: 38)
                .symbolEffect(.bounce, value: tab)
            VStack(alignment: .leading, spacing: 2) {
                Text(tab.title).font(.title2.weight(.semibold))
                Text(LocalizedStringKey(tab.subtitle)).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 24)
        .padding(.top, 14)
        .padding(.bottom, 2)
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
