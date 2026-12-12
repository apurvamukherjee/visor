import SwiftUI

/// JSON in syntax colors, with a fold button on every object and array.
/// A big document opens with everything below the second level folded.
struct JSONLensView: View {
    let node: JSONNode
    let height: CGFloat
    @State private var collapsed: Set<String>

    init(node: JSONNode, height: CGFloat = 220) {
        self.node = node
        self.height = height
        _collapsed = State(initialValue: node.lines().count > 150 ? node.containerPaths(fromDepth: 2) : [])
    }

    var body: some View {
        ScrollView([.vertical, .horizontal]) {
            LazyVStack(alignment: .leading, spacing: 1) {
                ForEach(node.lines(collapsed: collapsed)) { line in
                    JSONLineView(line: line, collapsed: collapsed.contains(line.path)) {
                        withAnimation(.smooth(duration: 0.2)) {
                            if collapsed.contains(line.path) { collapsed.remove(line.path) } else { collapsed.insert(line.path) }
                        }
                    }
                }
            }
            .padding(.vertical, 2)
        }
        .scrollIndicators(.automatic)
        .frame(height: height)
        .lensWell()
    }
}

private struct JSONLineView: View {
    let line: JSONNode.Line
    let collapsed: Bool
    let toggle: () -> Void

    // Close to Xcode's dark theme.
    private static let keyColor = Color(red: 0.40, green: 0.72, blue: 1.0)
    private static let stringColor = Color(red: 0.99, green: 0.47, blue: 0.40)
    private static let numberColor = Color(red: 0.83, green: 0.76, blue: 0.50)
    private static let literalColor = Color(red: 0.99, green: 0.37, blue: 0.64)
    private static let punctuation = Color.white.opacity(0.55)
    private static let maxShown = 240

    var body: some View {
        HStack(spacing: 0) {
            Color.clear.frame(width: CGFloat(line.depth) * 14, height: 1)
            if line.foldable {
                Button(action: toggle) {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 8, weight: .bold))
                        .rotationEffect(.degrees(collapsed ? 0 : 90))
                        .foregroundStyle(.secondary)
                        .frame(width: 12, height: 14)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PlainButtonStyle())
                .help(collapsed ? "Unfold" : "Fold")
                .accessibilityLabel(collapsed ? "Unfold" : "Fold")
            } else {
                Color.clear.frame(width: 12, height: 1)
            }
            text
                .font(.system(size: 11, design: .monospaced))
                .lineLimit(1)
                .fixedSize()
        }
    }

    private var text: Text {
        var pieces: [Text] = []
        if let key = line.key {
            pieces += [Text(verbatim: JSONNode.quoted(key)).foregroundColor(Self.keyColor), Self.mark(": ")]
        }
        switch line.content {
        case let .open(object):
            pieces.append(Self.mark(object ? "{" : "["))
        case let .close(object):
            pieces.append(Self.mark(object ? "}" : "]"))
        case let .folded(object, count):
            let open = object ? "{" : "[", close = object ? "}" : "]"
            if count == 0 {
                pieces.append(Self.mark(open + close))
            } else {
                pieces += [Self.mark(open + " "), Text(verbatim: "\(count)").foregroundColor(.secondary), Self.mark(" " + close)]
            }
        case let .scalar(node):
            pieces.append(scalar(node))
        }
        if line.comma {
            pieces.append(Self.mark(","))
        }
        return pieces.reduce(Text(verbatim: ""), +)
    }

    private static func mark(_ text: String) -> Text {
        Text(verbatim: text).foregroundColor(punctuation)
    }

    private func scalar(_ node: JSONNode) -> Text {
        var shown = node.scalarText
        if shown.count > Self.maxShown { shown = String(shown.prefix(Self.maxShown)) + "…" }
        switch node {
        case .string: return Text(verbatim: shown).foregroundColor(Self.stringColor)
        case .number: return Text(verbatim: shown).foregroundColor(Self.numberColor)
        default: return Text(verbatim: shown).foregroundColor(Self.literalColor)
        }
    }
}
