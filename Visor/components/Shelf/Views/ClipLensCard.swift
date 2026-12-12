import SwiftUI

/// What the lens decoded from a copied item: JSON you can fold, a JWT's
/// claims with its expiry, decoded Base64, URL parameters, a Unix time in
/// your time zone, or a color as a swatch. Every value has its own copy button.
struct ClipLensCard: View {
    let lens: ClipLens

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            content
        }
        .padding(12)
        .frame(width: 360, alignment: .topLeading)
    }

    @ViewBuilder
    private var content: some View {
        switch lens {
        case let .json(node):
            LensHeader(title: "JSON", detail: node.summary) {
                CopyButton(title: "Pretty", value: node.pretty)
                CopyButton(title: "Minified", value: node.minified)
            }
            JSONLensView(node: node)
        case let .jwt(jwt):
            JWTLensView(jwt: jwt)
        case let .base64(text, json):
            LensHeader(title: "Base64", detail: "\(text.count) characters decoded") {
                if let json {
                    CopyButton(title: "Pretty", value: json.pretty)
                }
                CopyButton(title: "Text", value: text)
            }
            if let json {
                JSONLensView(node: json)
            } else {
                ScrollView {
                    Text(text)
                        .font(.system(size: 11, design: .monospaced))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxHeight: 200)
                .fixedSize(horizontal: false, vertical: true)
                .lensWell()
            }
        case let .query(query):
            QueryLensView(query: query)
        case let .timestamp(date, milliseconds):
            TimestampLensView(date: date, milliseconds: milliseconds)
        case let .color(color):
            ColorLensView(color: color)
        }
    }
}

// MARK: - Parts

private struct LensHeader<Actions: View>: View {
    let title: String
    let detail: String
    @ViewBuilder let actions: Actions

    var body: some View {
        HStack(spacing: 6) {
            Text(title)
                .font(.system(size: 13, weight: .semibold, design: .rounded))
            Text(detail)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer(minLength: 6)
            actions
        }
    }
}

/// A small "Copy …" button that ticks once it has copied.
private struct CopyButton: View {
    let title: String
    let value: String
    @State private var copied = false

    var body: some View {
        Button {
            ClipboardWatcher.shared.copy(value)
            withAnimation(.smooth) { copied = true }
            Task {
                try? await Task.sleep(for: .seconds(1.2))
                withAnimation(.smooth) { copied = false }
            }
        } label: {
            Label(title, systemImage: copied ? "checkmark" : "doc.on.doc")
                .labelStyle(.titleAndIcon)
                .font(.system(size: 10, weight: .medium))
                .contentTransition(.symbolEffect(.replace))
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .foregroundStyle(copied ? Color.green : Color.primary)
                .background(Capsule().fill(.primary.opacity(0.08)))
                .contentShape(Capsule())
        }
        .buttonStyle(PlainButtonStyle())
        .help("Copy \(title.lowercased())")
    }
}

/// A labelled value, such as HEX or UTC, with a copy button at the end.
private struct ValueRow: View {
    let label: String
    let value: String
    var labelWidth: CGFloat = 58

    var body: some View {
        HStack(spacing: 8) {
            Text(label)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(width: labelWidth, alignment: .leading)
            Text(value.isEmpty ? "(empty)" : value)
                .font(.system(size: 11, design: .monospaced))
                .textSelection(.enabled)
                .lineLimit(2)
                .truncationMode(.middle)
                .frame(maxWidth: .infinity, alignment: .leading)
            IconCopyButton(value: value, label: label)
        }
    }
}

private struct IconCopyButton: View {
    let value: String
    let label: String
    @State private var copied = false

    var body: some View {
        Button {
            ClipboardWatcher.shared.copy(value)
            withAnimation(.smooth) { copied = true }
            Task {
                try? await Task.sleep(for: .seconds(1.2))
                withAnimation(.smooth) { copied = false }
            }
        } label: {
            Image(systemName: copied ? "checkmark" : "doc.on.doc")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(copied ? Color.green : Color.secondary)
                .contentTransition(.symbolEffect(.replace))
                .frame(width: 18, height: 18)
                .contentShape(Rectangle())
        }
        .buttonStyle(PlainButtonStyle())
        .help("Copy \(label)")
        .accessibilityLabel("Copy \(label)")
    }
}

extension View {
    /// The dark inset behind decoded text in the clipboard lens.
    func lensWell() -> some View {
        padding(8)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(.black.opacity(0.25)))
    }
}

private extension JSONNode {
    var summary: String {
        switch self {
        case let .object(members): members.count == 1 ? "1 key" : "\(members.count) keys"
        case let .array(items): items.count == 1 ? "1 item" : "\(items.count) items"
        default: ""
        }
    }
}

// MARK: - JWT

private struct JWTLensView: View {
    let jwt: ClipLens.JWT

    var body: some View {
        LensHeader(title: "JWT", detail: algorithm) {
            CopyButton(title: "Payload", value: jwt.payload.pretty)
        }
        if let expires = jwt.expires {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                ExpiryLine(expires: expires, now: context.date)
            }
        }
        SectionLabel(text: "Header")
        JSONLensView(node: jwt.header, height: CGFloat(min(jwt.header.lines().count, 5)) * 15 + 6)
        SectionLabel(text: "Payload")
        JSONLensView(node: jwt.payload, height: CGFloat(min(jwt.payload.lines().count, 10)) * 15 + 6)
        Text(footnote)
            .font(.system(size: 10))
            .foregroundStyle(.secondary)
    }

    private var algorithm: String {
        guard case let .string(alg) = jwt.header.member("alg") else { return "" }
        return "Signed with \(alg)"
    }

    private var footnote: String {
        var parts: [String] = []
        if let issued = jwt.issued { parts.append("Issued " + issued.formatted(date: .abbreviated, time: .shortened)) }
        if let notBefore = jwt.notBefore { parts.append("valid from " + notBefore.formatted(date: .abbreviated, time: .shortened)) }
        parts.append(jwt.hasSignature ? "Signature not checked" : "Unsigned")
        return parts.joined(separator: " · ")
    }
}

private struct SectionLabel: View {
    let text: String

    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 9, weight: .semibold))
            .foregroundStyle(.secondary)
            .padding(.bottom, -6)
    }
}

private struct ExpiryLine: View {
    let expires: Date
    let now: Date

    var body: some View {
        let left = expires.timeIntervalSince(now)
        HStack(spacing: 6) {
            Image(systemName: left > 0 ? "clock" : "exclamationmark.triangle.fill")
            Text(left > 0 ? "Expires in \(Self.countdown(left))" : "Expired \(expires.formatted(.relative(presentation: .named)))")
                .monospacedDigit()
            Spacer(minLength: 4)
            Text(expires.formatted(date: .abbreviated, time: .standard))
                .foregroundStyle(.secondary)
        }
        .font(.system(size: 11, weight: .medium))
        .foregroundStyle(left > 0 ? (left < 300 ? Color.orange : Color.primary) : Color.red)
    }

    /// `2d 4h`, `3h 12m`, `4m 05s`.
    static func countdown(_ seconds: TimeInterval) -> String {
        let total = Int(seconds)
        let days = total / 86400, hours = total % 86400 / 3600, minutes = total % 3600 / 60, secs = total % 60
        if days > 0 { return "\(days)d \(hours)h" }
        if hours > 0 { return "\(hours)h \(minutes)m" }
        return String(format: "%dm %02ds", minutes, secs)
    }
}

// MARK: - URL parameters

private struct QueryLensView: View {
    let query: ClipLens.Query

    var body: some View {
        LensHeader(title: "URL parameters", detail: query.base ?? "") {
            EmptyView()
        }
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                ForEach(query.items) { item in
                    ValueRow(label: item.name, value: item.value, labelWidth: 96)
                }
            }
        }
        .frame(maxHeight: 220)
        .fixedSize(horizontal: false, vertical: true)
        .lensWell()
    }
}

// MARK: - Unix time

private struct TimestampLensView: View {
    let date: Date
    let milliseconds: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(date.formatted(date: .complete, time: .standard))
                .font(.system(size: 15, weight: .semibold, design: .rounded))
            TimelineView(.periodic(from: .now, by: 30)) { _ in
                Text("\(date.formatted(.relative(presentation: .named))) · \(TimeZone.current.identifier)")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
        }
        VStack(alignment: .leading, spacing: 6) {
            ValueRow(label: "Local", value: date.formatted(date: .abbreviated, time: .standard))
            ValueRow(label: "UTC", value: date.formatted(.iso8601))
            ValueRow(label: milliseconds ? "Seconds" : "ms", value: milliseconds
                ? String(Int64(date.timeIntervalSince1970))
                : String(Int64((date.timeIntervalSince1970 * 1000).rounded())))
        }
        .lensWell()
    }
}

// MARK: - Color

private struct ColorLensView: View {
    let color: ClipLens.HexColor

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(color.swiftUI)
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(.white.opacity(0.15), lineWidth: 1))
                .frame(width: 84, height: 84)
                .background(
                    // Behind a see-through color, so its transparency shows.
                    CheckerBoard().clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                )
            VStack(alignment: .leading, spacing: 8) {
                ValueRow(label: "HEX", value: color.hex)
                ValueRow(label: "RGB", value: color.rgb)
                ValueRow(label: "HSL", value: color.hsl)
            }
            .frame(maxHeight: .infinity, alignment: .center)
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

private struct CheckerBoard: View {
    var body: some View {
        Canvas { context, size in
            let cell: CGFloat = 8
            for row in 0 ..< Int(size.height / cell) + 1 {
                for column in 0 ..< Int(size.width / cell) + 1 where (row + column).isMultiple(of: 2) {
                    let square = CGRect(x: CGFloat(column) * cell, y: CGFloat(row) * cell, width: cell, height: cell)
                    context.fill(Path(square), with: .color(.white.opacity(0.18)))
                }
            }
        }
    }
}
