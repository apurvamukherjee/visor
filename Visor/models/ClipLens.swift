import Foundation

/// What the shelf's clipboard lens recognises in something you copied, read
/// once when it's copied: JSON, a JWT, Base64, URL parameters, a Unix time or
/// a hex color. Everything is decoded here, on the Mac; nothing is sent
/// anywhere, and a JWT's signature is never checked.
///
/// Plain Foundation, so `scripts/check-cliplens.swift` can test it without the app.
enum ClipLens: Equatable {
    case json(JSONNode)
    case jwt(JWT)
    case base64(text: String, json: JSONNode?)
    case query(Query)
    case timestamp(Date, milliseconds: Bool)
    case color(HexColor)

    /// The chip on a clipboard card.
    var label: String {
        switch self {
        case .json: "JSON"
        case .jwt: "JWT"
        case .base64: "Base64"
        case .query: "Params"
        case .timestamp: "Time"
        case .color: "Color"
        }
    }

    // Long text is still copied and shown; it just isn't read for the lens.
    private static let maxLength = 20_000

    /// The first reading that fits, most specific first, or none.
    static func read(_ raw: String) -> ClipLens? {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, text.count <= maxLength else { return nil }
        if let color = HexColor(text) { return .color(color) }
        if let (date, inMilliseconds) = timestamp(text) { return .timestamp(date, milliseconds: inMilliseconds) }
        if let jwt = JWT(text) { return .jwt(jwt) }
        if let first = text.first, first == "{" || first == "[", let node = JSONNode.parse(text) { return .json(node) }
        if let query = Query(text) { return .query(query) }
        if let decoded = base64Text(text) { return .base64(text: decoded, json: JSONNode.parse(decoded)) }
        return nil
    }

    // MARK: Unix time

    // 2001 to 2100, so a phone number or an order id isn't read as a date.
    private static let seconds: ClosedRange<Double> = 1_000_000_000 ... 4_102_444_800

    /// Seconds (10 digits, maybe with a fraction) or milliseconds (13 digits).
    static func timestamp(_ text: String) -> (Date, Bool)? {
        let parts = text.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count <= 2, parts.allSatisfy({ !$0.isEmpty && $0.allSatisfy(\.isASCII) && $0.allSatisfy(\.isNumber) }),
              let value = Double(text) else { return nil }
        let whole = parts[0].count
        if whole == 10, seconds.contains(value) { return (Date(timeIntervalSince1970: value), false) }
        if whole == 13, parts.count == 1, seconds.contains(value / 1000) { return (Date(timeIntervalSince1970: value / 1000), true) }
        return nil
    }

    // MARK: Base64

    /// Base64 (standard or URL-safe) that decodes to readable UTF-8 text.
    static func base64Text(_ text: String) -> String? {
        let compact = text.filter { !$0.isNewline }
        guard compact.count >= 8, compact.count % 4 != 1, !compact.allSatisfy(\.isNumber),
              compact.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || "+/-_=".contains($0)) }) else { return nil }
        // Padding only at the end, at most two.
        let unpadded = compact.reversed().drop { $0 == "=" }
        guard compact.count - unpadded.count <= 2, !unpadded.contains("=") else { return nil }
        guard let data = base64Data(compact), let decoded = String(data: data, encoding: .utf8),
              decoded.count >= 4, isReadable(decoded) else { return nil }
        return decoded
    }

    /// Bytes from standard or URL-safe Base64, with or without padding.
    static func base64Data(_ text: String) -> Data? {
        var standard = text.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        standard = String(standard.reversed().drop { $0 == "=" }.reversed())
        if standard.count % 4 != 0 { standard += String(repeating: "=", count: 4 - standard.count % 4) }
        return Data(base64Encoded: standard)
    }

    private static func isReadable(_ text: String) -> Bool {
        text.unicodeScalars.allSatisfy { scalar in
            scalar == "\n" || scalar == "\r" || scalar == "\t" || !(scalar.properties.generalCategory == .control
                || scalar.properties.generalCategory == .unassigned || scalar == "\u{FFFD}")
        }
    }
}

// MARK: - JWT

extension ClipLens {
    /// A JSON Web Token's header and claims. The signature isn't checked.
    struct JWT: Equatable {
        let header: JSONNode
        let payload: JSONNode
        let hasSignature: Bool

        init?(_ text: String) {
            let parts = text.split(separator: ".", omittingEmptySubsequences: false)
            guard parts.count == 3, !parts[0].isEmpty, !parts[1].isEmpty,
                  parts.allSatisfy({ $0.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" || $0 == "=") } }),
                  let headerData = ClipLens.base64Data(String(parts[0])), let header = JSONNode.parse(data: headerData),
                  header.member("alg") != nil || header.member("typ") != nil,
                  let payloadData = ClipLens.base64Data(String(parts[1])), let payload = JSONNode.parse(data: payloadData),
                  case .object = payload else { return nil }
            self.header = header
            self.payload = payload
            hasSignature = !parts[2].isEmpty
        }

        var expires: Date? { date("exp") }
        var issued: Date? { date("iat") }
        var notBefore: Date? { date("nbf") }

        private func date(_ claim: String) -> Date? {
            guard case let .number(raw) = payload.member(claim), let seconds = Double(raw) else { return nil }
            return Date(timeIntervalSince1970: seconds)
        }
    }
}

// MARK: - URL parameters

extension ClipLens {
    /// A link's query, or a bare `a=1&b=2` string, with every value decoded.
    struct Query: Equatable {
        struct Item: Equatable, Identifiable {
            let id: Int
            let name: String
            let value: String
        }

        /// `host/path` for a link, nil for a bare query string.
        let base: String?
        let items: [Item]

        init?(_ text: String) {
            guard !text.contains(where: \.isWhitespace) else { return nil }
            let query: Substring
            if let url = URL(string: text), let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https", let host = url.host() {
                guard let mark = text.firstIndex(of: "?") else { return nil }
                let end = text[mark...].firstIndex(of: "#") ?? text.endIndex
                query = text[text.index(after: mark) ..< end]
                base = host + url.path()
            } else {
                // A bare query needs two pairs or a leading "?", so `x=1` in code isn't one.
                let trimmed = text.hasPrefix("?") ? text.dropFirst() : Substring(text)
                guard text.hasPrefix("?") || trimmed.contains("&") else { return nil }
                query = trimmed
                base = nil
            }
            var items: [Item] = []
            for pair in query.split(separator: "&") {
                let halves = pair.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
                let name = Self.decode(halves[0])
                guard !name.isEmpty else { return nil }
                if base == nil {
                    // A bare query's names look like names, not prose.
                    guard halves.count == 2, halves[0].allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || "_-.[]%".contains($0)) }) else { return nil }
                }
                items.append(Item(id: items.count, name: name, value: halves.count == 2 ? Self.decode(halves[1]) : ""))
            }
            guard !items.isEmpty else { return nil }
            self.items = items
        }

        static func decode(_ part: Substring) -> String {
            let spaced = part.replacingOccurrences(of: "+", with: " ")
            return spaced.removingPercentEncoding ?? spaced
        }
    }
}

// MARK: - Hex color

extension ClipLens {
    /// `#RGB`, `#RGBA`, `#RRGGBB` or `#RRGGBBAA`.
    struct HexColor: Equatable {
        /// 0...255 each.
        let red: Int, green: Int, blue: Int
        /// 0...255; 255 is opaque.
        let alpha: Int

        init?(_ text: String) {
            guard text.hasPrefix("#") else { return nil }
            var digits = String(text.dropFirst())
            guard [3, 4, 6, 8].contains(digits.count), digits.allSatisfy(\.isHexDigit) else { return nil }
            if digits.count <= 4 { digits = digits.map { "\($0)\($0)" }.joined() }
            if digits.count == 6 { digits += "FF" }
            guard let value = UInt32(digits, radix: 16) else { return nil }
            red = Int(value >> 24 & 0xFF)
            green = Int(value >> 16 & 0xFF)
            blue = Int(value >> 8 & 0xFF)
            alpha = Int(value & 0xFF)
        }

        var opaque: Bool { alpha == 255 }
        private var alphaText: String { String(format: "%g", (Double(alpha) / 255 * 100).rounded() / 100) }

        var hex: String {
            String(format: "#%02X%02X%02X", red, green, blue) + (opaque ? "" : String(format: "%02X", alpha))
        }

        var rgb: String {
            opaque ? "rgb(\(red), \(green), \(blue))" : "rgba(\(red), \(green), \(blue), \(alphaText))"
        }

        var hsl: String {
            let value = hslValues
            let parts = "\(value.hue), \(value.saturation)%, \(value.lightness)%"
            return opaque ? "hsl(\(parts))" : "hsla(\(parts), \(alphaText))"
        }

        struct HSL: Equatable {
            let hue: Int, saturation: Int, lightness: Int
        }

        /// Hue in degrees, saturation and lightness in percent, rounded.
        var hslValues: HSL {
            let r = Double(red) / 255, g = Double(green) / 255, b = Double(blue) / 255
            let high = max(r, g, b), low = min(r, g, b), lightness = (high + low) / 2
            let delta = high - low
            guard delta > 0 else { return HSL(hue: 0, saturation: 0, lightness: Int((lightness * 100).rounded())) }
            let saturation = delta / (1 - abs(2 * lightness - 1))
            var hue: Double
            switch high {
            case r: hue = ((g - b) / delta).truncatingRemainder(dividingBy: 6)
            case g: hue = (b - r) / delta + 2
            default: hue = (r - g) / delta + 4
            }
            hue *= 60
            if hue < 0 { hue += 360 }
            return HSL(hue: Int(hue.rounded()) % 360, saturation: Int((saturation * 100).rounded()), lightness: Int((lightness * 100).rounded()))
        }
    }
}
