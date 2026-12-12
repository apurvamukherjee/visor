import SwiftUI

/// Visor: the timings the island moves with, in one place, so the notch shape
/// and the content inside it run on the same spring and land together.
enum NotchMotion {
    /// The notch opening: a little give at the end, like the Dynamic Island.
    static let open = Animation.spring(response: 0.42, dampingFraction: 0.8, blendDuration: 0)
    /// The notch closing: no overshoot, so it settles into the hardware notch.
    static let close = Animation.spring(response: 0.45, dampingFraction: 1.0, blendDuration: 0)
    /// With Reduce Motion on, size changes still happen, but quickly and with no bounce.
    static let reduced = Animation.smooth(duration: 0.22)
    /// Tab switches and other content swaps inside the open notch.
    static let swap = Animation.smooth(duration: 0.2)
    /// Hover and press highlights on buttons.
    static let hover = Animation.smooth(duration: 0.18)

    static func state(open isOpen: Bool, reduceMotion: Bool) -> Animation {
        if reduceMotion { return reduced }
        return isOpen ? open : close
    }

    /// The open content coming in and going out. It grows a little from the
    /// top and sharpens from a light blur, on the same spring as the shape.
    /// With Reduce Motion on it only fades.
    static func content(reduceMotion: Bool) -> AnyTransition {
        if reduceMotion {
            return .opacity.animation(reduced)
        }
        return .asymmetric(
            insertion: .scale(scale: 0.94, anchor: .top)
                .combined(with: .opacity)
                .combined(with: .blur(radius: 6))
                .animation(open),
            removal: .scale(scale: 0.96, anchor: .top)
                .combined(with: .opacity)
                .combined(with: .blur(radius: 4))
                .animation(close)
        )
    }
}

private struct BlurTransition: ViewModifier {
    let radius: CGFloat

    func body(content: Content) -> some View {
        content.blur(radius: radius)
    }
}

extension AnyTransition {
    /// Fades the blur in or out with the rest of the transition.
    static func blur(radius: CGFloat) -> AnyTransition {
        .modifier(active: BlurTransition(radius: radius), identity: BlurTransition(radius: 0))
    }
}

/// Visor: a soft highlight under a button while the pointer is on it, and a
/// small press-in when it's clicked. Springs, so a quick pass over the button
/// never jumps.
struct HoverHighlight<S: Shape>: ViewModifier {
    var shape: S
    var opacity: Double = 0.14
    @State private var hovering = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var isEnabled

    func body(content: Content) -> some View {
        content
            .background {
                shape.fill(.white.opacity(hovering && isEnabled ? opacity : 0))
            }
            .onHover { inside in
                withAnimation(reduceMotion ? nil : NotchMotion.hover) { hovering = inside }
            }
    }
}

/// A plain button that presses in slightly while held.
struct PressableButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.92 : 1)
            .opacity(configuration.isPressed ? 0.8 : 1)
            .animation(.snappy(duration: 0.18), value: configuration.isPressed)
    }
}

extension View {
    func hoverHighlight<S: Shape>(_ shape: S, opacity: Double = 0.14) -> some View {
        modifier(HoverHighlight(shape: shape, opacity: opacity))
    }
}
