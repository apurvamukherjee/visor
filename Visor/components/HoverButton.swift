import SwiftUI

struct HoverButton: View {
    var icon: String
    var iconColor: Color = .primary
    var scale: Image.Scale = .medium
    var action: () -> Void
    var contentTransition: ContentTransition = .symbolEffect

    var body: some View {
        let size = CGFloat(scale == .large ? 40 : 30)

        Button(action: action) {
            Image(systemName: icon)
                .foregroundColor(iconColor)
                .contentTransition(contentTransition)
                .font(scale == .large ? .largeTitle : .body)
                .frame(width: size, height: size)
                // Visor: a soft white wash on hover, eased by a spring, and a
                // small press-in, in place of a flat grey disc that cut in.
                .hoverHighlight(Capsule(), opacity: 0.12)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
    }
}
