import SwiftUI

/// A finished timer, opened out of the notch the way the iPhone's Dynamic
/// Island shows one: what ended, then Repeat and Stop.
struct TimerAlertView: View {
    @ObservedObject private var timer = TimerManager.shared
    /// The open notch's header has a row's height to spare, not a card's.
    var compact = false

    private var length: String {
        timer.minutes % 60 == 0 && timer.minutes > 0 ? "\(timer.minutes / 60) hr" : "\(timer.minutes) min"
    }

    var body: some View {
        HStack(spacing: compact ? 6 : 12) {
            if !compact {
                Image(systemName: "timer")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.orange)
                    .symbolEffect(.pulse)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(.orange.opacity(0.18)))
            }
            VStack(alignment: .leading, spacing: 1) {
                Text("Timer")
                    .font(.system(size: compact ? 12 : 14, weight: .semibold))
                    .foregroundStyle(.white)
                if !compact {
                    Text("Done · \(length)")
                        .font(.system(.callout, weight: .medium).monospacedDigit())
                        .foregroundStyle(.orange)
                }
            }
            .fixedSize()
            if !compact { Spacer(minLength: 24) }
            circleButton("arrow.counterclockwise", fill: .white.opacity(0.16), tint: .white, label: "Repeat \(length)") {
                timer.repeatLast()
            }
            circleButton("xmark", fill: .orange, tint: .black, label: "Stop") {
                timer.cancel()
            }
        }
        .frame(width: compact ? nil : 300)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Timer done")
    }

    private func circleButton(
        _ symbol: String, fill: Color, tint: Color, label: String, action: @escaping () -> Void
    ) -> some View {
        let side: CGFloat = compact ? 26 : 36
        return Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: compact ? 11 : 15, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: side, height: side)
                .background(Circle().fill(fill))
                .contentShape(Circle())
        }
        .buttonStyle(PlainButtonStyle())
        .help(label)
        .accessibilityLabel(label)
    }
}
