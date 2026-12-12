import AppIntents
import SwiftUI
import WidgetKit

/// How a widget looks, picked per widget in its Edit Widget sheet.
enum WidgetTheme: String, AppEnum, CaseIterable {
    case glass
    case blackedOut
    case flat
    case aurora
    case terminal
    case paper

    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Theme"
    static var caseDisplayRepresentations: [WidgetTheme: DisplayRepresentation] = [
        .glass: "Glass",
        .blackedOut: "Blacked Out",
        .flat: "Flat",
        .aurora: "Aurora",
        .terminal: "Terminal",
        .paper: "Paper",
    ]
}

/// The colours and type one theme draws with.
struct ThemeStyle {
    var primary: Color
    var secondary: Color
    var rowFill: Color
    var rowStroke: Color
    var divider: Color
    var accent: Color
    var working: Color
    var waiting: Color
    var done: Color
    var failed: Color
    var design: Font.Design = .default
    var scheme: ColorScheme = .dark
    var rowRadius: CGFloat = 8

    /// In the desktop's tinted and vibrant modes macOS paints the widget
    /// itself, so colours give way to the system's primary and secondary.
    static func resolve(_ theme: WidgetTheme, mode: WidgetRenderingMode) -> ThemeStyle {
        var style = base(theme)
        if mode != .fullColor {
            style.primary = .primary
            style.secondary = .secondary
            style.rowFill = .primary.opacity(0.08)
            style.rowStroke = .clear
            style.divider = .primary.opacity(0.15)
            style.accent = .primary
            style.working = .primary
            style.waiting = .primary
            style.done = .primary
            style.failed = .primary
        }
        return style
    }

    private static func base(_ theme: WidgetTheme) -> ThemeStyle {
        let green = Color(red: 0.36, green: 1, blue: 0.52)
        return switch theme {
        case .glass:
            ThemeStyle(primary: .white, secondary: .white.opacity(0.65), rowFill: .white.opacity(0.12),
                       rowStroke: .white.opacity(0.22), divider: .white.opacity(0.18), accent: Color(red: 0.55, green: 0.78, blue: 1),
                       working: Color(red: 0.55, green: 0.78, blue: 1), waiting: .orange, done: .green, failed: Color(red: 1, green: 0.42, blue: 0.4),
                       rowRadius: 10)
        case .blackedOut:
            // The notch's own look: pure black, white type, nothing else.
            ThemeStyle(primary: .white, secondary: Color(white: 0.55), rowFill: .white.opacity(0.06),
                       rowStroke: .clear, divider: .white.opacity(0.08), accent: .white,
                       working: .white, waiting: .orange, done: .green, failed: .red)
        case .flat:
            ThemeStyle(primary: .white, secondary: .white.opacity(0.6), rowFill: .white.opacity(0.07),
                       rowStroke: .clear, divider: .white.opacity(0.1), accent: Color(red: 0.36, green: 0.6, blue: 1),
                       working: Color(red: 0.36, green: 0.6, blue: 1), waiting: Color(red: 1, green: 0.62, blue: 0.2),
                       done: Color(red: 0.3, green: 0.82, blue: 0.5), failed: Color(red: 1, green: 0.36, blue: 0.36),
                       rowRadius: 6)
        case .aurora:
            ThemeStyle(primary: .white, secondary: .white.opacity(0.72), rowFill: .white.opacity(0.14),
                       rowStroke: .white.opacity(0.12), divider: .white.opacity(0.2), accent: Color(red: 0.62, green: 1, blue: 0.9),
                       working: Color(red: 0.62, green: 1, blue: 0.9), waiting: Color(red: 1, green: 0.8, blue: 0.4),
                       done: Color(red: 0.55, green: 1, blue: 0.6), failed: Color(red: 1, green: 0.5, blue: 0.6),
                       rowRadius: 10)
        case .terminal:
            ThemeStyle(primary: green, secondary: green.opacity(0.6), rowFill: green.opacity(0.06),
                       rowStroke: green.opacity(0.18), divider: green.opacity(0.2), accent: green,
                       working: green, waiting: Color(red: 1, green: 0.8, blue: 0.2), done: green,
                       failed: Color(red: 1, green: 0.35, blue: 0.3), design: .monospaced, rowRadius: 2)
        case .paper:
            ThemeStyle(primary: Color(white: 0.1), secondary: Color(white: 0.42), rowFill: .black.opacity(0.05),
                       rowStroke: .black.opacity(0.06), divider: .black.opacity(0.1), accent: Color(red: 0.1, green: 0.42, blue: 0.95),
                       working: Color(red: 0.1, green: 0.42, blue: 0.95), waiting: Color(red: 0.88, green: 0.45, blue: 0),
                       done: Color(red: 0.1, green: 0.6, blue: 0.3), failed: Color(red: 0.85, green: 0.15, blue: 0.15),
                       design: .rounded, scheme: .light)
        }
    }
}

/// What each theme puts behind the widget.
struct ThemeBackground: View {
    let theme: WidgetTheme

    var body: some View {
        switch theme {
        case .glass:
            ZStack {
                Rectangle().fill(.ultraThinMaterial)
                LinearGradient(colors: [.white.opacity(0.24), .white.opacity(0.05), .white.opacity(0.1)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                // The light catching the top edge of a pane of glass.
                LinearGradient(colors: [.white.opacity(0.18), .clear], startPoint: .top, endPoint: .center)
            }
            .environment(\.colorScheme, .dark)
        case .blackedOut:
            Color.black
        case .flat:
            Color(red: 0.11, green: 0.12, blue: 0.14)
        case .aurora:
            ZStack {
                LinearGradient(colors: [Color(red: 0.2, green: 0.1, blue: 0.45), Color(red: 0.05, green: 0.25, blue: 0.5)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                RadialGradient(colors: [Color(red: 0.1, green: 0.85, blue: 0.7).opacity(0.55), .clear],
                               center: .bottomTrailing, startRadius: 0, endRadius: 220)
                RadialGradient(colors: [Color(red: 0.95, green: 0.3, blue: 0.7).opacity(0.4), .clear],
                               center: .topLeading, startRadius: 0, endRadius: 180)
            }
        case .terminal:
            ZStack {
                Color(red: 0.02, green: 0.05, blue: 0.03)
                // Faint scan lines.
                VStack(spacing: 2) {
                    ForEach(0 ..< 120, id: \.self) { _ in
                        Rectangle().fill(Color.green.opacity(0.025)).frame(height: 1)
                    }
                }
                .frame(maxHeight: .infinity, alignment: .top)
                .clipped()
            }
        case .paper:
            Color(red: 0.97, green: 0.96, blue: 0.93)
        }
    }
}

extension View {
    /// The theme's background, colour scheme and type, for any widget.
    func themed(_ theme: WidgetTheme, style: ThemeStyle) -> some View {
        self
            .environment(\.colorScheme, style.scheme)
            .fontDesign(style.design)
            .containerBackground(for: .widget) { ThemeBackground(theme: theme) }
    }
}
