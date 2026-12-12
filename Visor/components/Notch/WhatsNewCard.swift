import SwiftUI

/// The open notch's first look after an update: the release's top notes.
struct WhatsNewCard: View {
    @ObservedObject private var whatsNew = WhatsNew.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "sparkles")
                    .foregroundStyle(Color.effectiveAccent)
                    .symbolEffect(.bounce, value: appeared)
                Text("New in Visor \(WhatsNew.version)")
                    .font(.system(.title3, weight: .semibold))
                    .foregroundStyle(.white)
                Spacer()
                Button("See All") {
                    whatsNew.dismiss()
                    SettingsWindowController.shared.showWindow(pane: SettingsTab.about.slug, anchor: "whatsNew")
                }
                .buttonStyle(PlainButtonStyle())
                .font(.system(.callout, weight: .medium))
                .foregroundStyle(.gray)
                Button("Got It") { withAnimation(.smooth) { whatsNew.dismiss() } }
                    .buttonStyle(PlainButtonStyle())
                    .font(.system(.callout, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .frame(height: 24)
                    .background(Capsule().fill(Color.effectiveAccent))
                    .keyboardShortcut(.defaultAction)
            }
            ForEach(Array(WhatsNew.notes.prefix(3).enumerated()), id: \.offset) { index, note in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Circle().fill(Color.effectiveAccent).frame(width: 5, height: 5)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(note.headline)
                            .font(.system(.callout, weight: .semibold))
                            .foregroundStyle(.white)
                        Text(note.detail)
                            .font(.system(.subheadline))
                            .foregroundStyle(.gray)
                            .lineLimit(1)
                    }
                }
                .opacity(appeared ? 1 : 0)
                .offset(y: appeared || reduceMotion ? 0 : 6)
                .animation(reduceMotion ? nil : .smooth.delay(0.08 * Double(index)), value: appeared)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onAppear { appeared = true }
    }
}
