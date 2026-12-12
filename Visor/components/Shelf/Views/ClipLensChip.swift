import SwiftUI

/// The small type chip on a clipboard card (JSON, JWT, Color, …). Hovering it
/// peeks at the lens card below the shelf; a click keeps the card open until
/// it's clicked again or dismissed. While the card is up the notch stays open,
/// the same way the battery and audio output menus do.
struct ClipLensChip: View {
    let lens: ClipLens
    @EnvironmentObject private var vm: VisorViewModel
    @State private var showing = false
    @State private var pinned = false
    @State private var hoveringChip = false
    @State private var hoveringCard = false
    @State private var pending: Task<Void, Never>?

    var body: some View {
        Button {
            pending?.cancel()
            if showing, pinned {
                showing = false
            } else {
                pinned = true
                showing = true
            }
        } label: {
            label
        }
        .buttonStyle(PlainButtonStyle())
        .help("Open the \(lens.label) lens")
        .accessibilityLabel("\(lens.label). Opens the lens")
        .onHover { hovering in
            hoveringChip = hovering
            if hovering, !showing {
                schedule(after: .milliseconds(300)) { showing = true }
            } else if !hovering {
                scheduleClose()
            }
        }
        .popover(isPresented: $showing, arrowEdge: .bottom) {
            ClipLensCard(lens: lens)
                .onHover { hovering in
                    hoveringCard = hovering
                    if hovering { pending?.cancel() } else { scheduleClose() }
                }
        }
        .onChange(of: showing) { _, showing in
            vm.isPopoverActive = showing
            if !showing { pinned = false }
        }
        .onDisappear {
            pending?.cancel()
            if showing { vm.isPopoverActive = false }
        }
    }

    private var label: some View {
        HStack(spacing: 3) {
            if case let .color(color) = lens {
                Circle()
                    .fill(color.swiftUI)
                    .overlay(Circle().strokeBorder(.white.opacity(0.35), lineWidth: 0.5))
                    .frame(width: 7, height: 7)
            }
            Text(lens.label)
                .font(.system(size: 9, weight: .semibold, design: .rounded))
                .lineLimit(1)
                .fixedSize()
        }
        .padding(.horizontal, 5)
        .padding(.vertical, 2)
        .foregroundStyle(showing ? Color.black : Color.effectiveAccent)
        .background(Capsule().fill(showing ? Color.effectiveAccent : Color.effectiveAccent.opacity(hoveringChip ? 0.32 : 0.2)))
        .contentShape(Capsule())
        .animation(.smooth(duration: 0.15), value: showing)
        .animation(.smooth(duration: 0.15), value: hoveringChip)
    }

    /// A peek closes once the pointer has left both the chip and the card.
    private func scheduleClose() {
        guard !pinned else { return }
        schedule(after: .milliseconds(350)) {
            if !hoveringChip, !hoveringCard { showing = false }
        }
    }

    private func schedule(after delay: Duration, _ action: @escaping @MainActor () -> Void) {
        pending?.cancel()
        pending = Task { @MainActor in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled else { return }
            action()
        }
    }
}

extension ClipLens.HexColor {
    var swiftUI: Color {
        Color(.sRGB, red: Double(red) / 255, green: Double(green) / 255, blue: Double(blue) / 255, opacity: Double(alpha) / 255)
    }
}
