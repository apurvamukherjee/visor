import Foundation

/// JSON kept in the order it was written, for the clipboard lens's pretty and
/// minified copies and its foldable view. (`JSONSerialization` loses key order.)
indirect enum JSONNode: Equatable {
    struct Member: Equatable {
        let key: String
        let value: JSONNode
    }

    case object([Member])
    case array([JSONNode])
    case string(String)
    /// The number as written, so `1.50` and big ids copy back unchanged.
    case number(String)
    case bool(Bool)
    case null

    func member(_ key: String) -> JSONNode? {
        guard case let .object(members) = self else { return nil }
        return members.first { $0.key == key }?.value
    }

    var isContainer: Bool {
        switch self {
        case .object, .array: true
        default: false
        }
    }

    /// How many members or elements, for a folded line's `{ 3 }`.
    var count: Int {
        switch self {
        case let .object(members): members.count
        case let .array(items): items.count
        default: 0
        }
    }

    // MARK: Writing

    /// Two-space indents, `"key": value`, keys in their original order.
    var pretty: String {
        var out = ""
        write(to: &out, indent: 0, pretty: true)
        return out
    }

    var minified: String {
        var out = ""
        write(to: &out, indent: 0, pretty: false)
        return out
    }

    /// A string, number, bool or null as it reads in JSON.
    var scalarText: String {
        switch self {
        case let .string(value): Self.quoted(value)
        case let .number(raw): raw
        case let .bool(value): value ? "true" : "false"
        case .null: "null"
        case .object: "{}"
        case .array: "[]"
        }
    }

    private func write(to out: inout String, indent: Int, pretty: Bool) {
        let pad = pretty ? String(repeating: "  ", count: indent + 1) : ""
        let close = pretty ? String(repeating: "  ", count: indent) : ""
        let newline = pretty ? "\n" : ""
        switch self {
        case let .object(members):
            guard !members.isEmpty else { out += "{}"; return }
            out += "{" + newline
            for (index, member) in members.enumerated() {
                out += pad + Self.quoted(member.key) + (pretty ? ": " : ":")
                member.value.write(to: &out, indent: indent + 1, pretty: pretty)
                out += (index < members.count - 1 ? "," : "") + newline
            }
            out += close + "}"
        case let .array(items):
            guard !items.isEmpty else { out += "[]"; return }
            out += "[" + newline
            for (index, item) in items.enumerated() {
                out += pad
                item.write(to: &out, indent: indent + 1, pretty: pretty)
                out += (index < items.count - 1 ? "," : "") + newline
            }
            out += close + "]"
        default:
            out += scalarText
        }
    }

    static func quoted(_ string: String) -> String {
        var out = "\""
        for scalar in string.unicodeScalars {
            switch scalar {
            case "\"": out += "\\\""
            case "\\": out += "\\\\"
            case "\n": out += "\\n"
            case "\r": out += "\\r"
            case "\t": out += "\\t"
            case "\u{08}": out += "\\b"
            case "\u{0C}": out += "\\f"
            case _ where scalar.value < 0x20: out += String(format: "\\u%04x", scalar.value)
            default: out.unicodeScalars.append(scalar)
            }
        }
        return out + "\""
    }

    // MARK: Folding

    /// One line of the lens's JSON view.
    struct Line: Equatable, Identifiable {
        enum Content: Equatable {
            /// `{` or `[` of an open container.
            case open(object: Bool)
            /// `}` or `]`.
            case close(object: Bool)
            /// A folded or empty container, drawn `{ 3 }` or `{}`.
            case folded(object: Bool, count: Int)
            case scalar(JSONNode)
        }

        let id: String
        /// The container this line opens or folds, for the fold button.
        let path: String
        let depth: Int
        let key: String?
        let content: Content
        let comma: Bool

        var foldable: Bool {
            switch content {
            case .open: true
            case let .folded(_, count): count > 0
            default: false
            }
        }
    }

    /// The lines to draw, with the containers at `collapsed` paths folded.
    func lines(collapsed: Set<String> = []) -> [Line] {
        var out: [Line] = []
        appendLines(to: &out, key: nil, path: "$", depth: 0, comma: false, collapsed: collapsed)
        return out
    }

    /// Paths of every container at `depth` or deeper, to fold a big document.
    func containerPaths(fromDepth depth: Int) -> Set<String> {
        var out: Set<String> = []
        for line in lines() where line.depth >= depth && line.foldable {
            out.insert(line.path)
        }
        return out
    }

    private func appendLines(to out: inout [Line], key: String?, path: String, depth: Int, comma: Bool, collapsed: Set<String>) {
        let children: [(String?, JSONNode)]
        let object: Bool
        switch self {
        case let .object(members):
            children = members.map { ($0.key, $0.value) }
            object = true
        case let .array(items):
            children = items.map { (nil, $0) }
            object = false
        default:
            out.append(Line(id: path, path: path, depth: depth, key: key, content: .scalar(self), comma: comma))
            return
        }
        if children.isEmpty || collapsed.contains(path) {
            out.append(Line(id: path, path: path, depth: depth, key: key, content: .folded(object: object, count: children.count), comma: comma))
            return
        }
        out.append(Line(id: path + "<", path: path, depth: depth, key: key, content: .open(object: object), comma: false))
        for (index, child) in children.enumerated() {
            child.1.appendLines(to: &out, key: child.0, path: path + "/\(index)", depth: depth + 1,
                                comma: index < children.count - 1, collapsed: collapsed)
        }
        out.append(Line(id: path + ">", path: path, depth: depth, key: nil, content: .close(object: object), comma: comma))
    }

    // MARK: Reading

    static func parse(_ text: String) -> JSONNode? {
        parse(data: Data(text.utf8))
    }

    /// A whole JSON object or array, or nil. A lone string or number isn't one.
    static func parse(data: Data) -> JSONNode? {
        var parser = Parser(bytes: [UInt8](data))
        guard let node = parser.value(depth: 0), node.isContainer else { return nil }
        parser.skipSpace()
        return parser.index == parser.bytes.count ? node : nil
    }

    private struct Parser {
        let bytes: [UInt8]
        var index = 0
        // Deep enough for any real document, shallow enough not to blow the stack.
        static let maxDepth = 256

        mutating func skipSpace() {
            while index < bytes.count, [0x20, 0x0A, 0x0D, 0x09].contains(bytes[index]) { index += 1 }
        }

        mutating func value(depth: Int) -> JSONNode? {
            guard depth < Self.maxDepth else { return nil }
            skipSpace()
            guard index < bytes.count else { return nil }
            switch bytes[index] {
            case UInt8(ascii: "{"): return object(depth: depth)
            case UInt8(ascii: "["): return array(depth: depth)
            case UInt8(ascii: "\""): return string().map(JSONNode.string)
            case UInt8(ascii: "t"): return literal("true", .bool(true))
            case UInt8(ascii: "f"): return literal("false", .bool(false))
            case UInt8(ascii: "n"): return literal("null", .null)
            default: return number()
            }
        }

        private mutating func object(depth: Int) -> JSONNode? {
            index += 1
            var members: [Member] = []
            skipSpace()
            if index < bytes.count, bytes[index] == UInt8(ascii: "}") { index += 1; return .object([]) }
            while true {
                skipSpace()
                guard index < bytes.count, bytes[index] == UInt8(ascii: "\""), let key = string() else { return nil }
                skipSpace()
                guard index < bytes.count, bytes[index] == UInt8(ascii: ":") else { return nil }
                index += 1
                guard let value = value(depth: depth + 1) else { return nil }
                members.append(Member(key: key, value: value))
                skipSpace()
                guard index < bytes.count else { return nil }
                if bytes[index] == UInt8(ascii: ",") { index += 1; continue }
                if bytes[index] == UInt8(ascii: "}") { index += 1; return .object(members) }
                return nil
            }
        }

        private mutating func array(depth: Int) -> JSONNode? {
            index += 1
            var items: [JSONNode] = []
            skipSpace()
            if index < bytes.count, bytes[index] == UInt8(ascii: "]") { index += 1; return .array([]) }
            while true {
                guard let item = value(depth: depth + 1) else { return nil }
                items.append(item)
                skipSpace()
                guard index < bytes.count else { return nil }
                if bytes[index] == UInt8(ascii: ",") { index += 1; continue }
                if bytes[index] == UInt8(ascii: "]") { index += 1; return .array(items) }
                return nil
            }
        }

        private mutating func literal(_ word: String, _ node: JSONNode) -> JSONNode? {
            let utf8 = Array(word.utf8)
            guard index + utf8.count <= bytes.count, Array(bytes[index ..< index + utf8.count]) == utf8 else { return nil }
            index += utf8.count
            return node
        }

        private mutating func digits() -> Int {
            let from = index
            while index < bytes.count, (UInt8(ascii: "0") ... UInt8(ascii: "9")).contains(bytes[index]) { index += 1 }
            return index - from
        }

        private mutating func number() -> JSONNode? {
            let start = index
            if index < bytes.count, bytes[index] == UInt8(ascii: "-") { index += 1 }
            let whole = digits()
            // No leading zeros: `0` and `0.5`, not `01`.
            guard whole > 0, whole == 1 || bytes[index - whole] != UInt8(ascii: "0") else { return nil }
            if index < bytes.count, bytes[index] == UInt8(ascii: ".") {
                index += 1
                guard digits() > 0 else { return nil }
            }
            if index < bytes.count, bytes[index] == UInt8(ascii: "e") || bytes[index] == UInt8(ascii: "E") {
                index += 1
                if index < bytes.count, bytes[index] == UInt8(ascii: "+") || bytes[index] == UInt8(ascii: "-") { index += 1 }
                guard digits() > 0 else { return nil }
            }
            return String(bytes: bytes[start ..< index], encoding: .utf8).map(JSONNode.number)
        }

        /// Appends the plain bytes `run ..< end` (valid UTF-8) to `scalars`.
        private func append(_ run: Int, _ end: Int, to scalars: inout String.UnicodeScalarView) -> Bool {
            guard end > run else { return true }
            guard let piece = String(bytes: bytes[run ..< end], encoding: .utf8) else { return false }
            scalars.append(contentsOf: piece.unicodeScalars)
            return true
        }

        private mutating func string() -> String? {
            index += 1
            var scalars = String.UnicodeScalarView()
            var run = index
            while index < bytes.count {
                let byte = bytes[index]
                if byte == UInt8(ascii: "\"") {
                    guard append(run, index, to: &scalars) else { return nil }
                    index += 1
                    return String(scalars)
                }
                guard byte >= 0x20 else { return nil }
                guard byte == UInt8(ascii: "\\") else {
                    index += 1
                    continue
                }
                guard append(run, index, to: &scalars), index + 1 < bytes.count else { return nil }
                index += 1
                let escaped = bytes[index]
                index += 1
                if escaped == UInt8(ascii: "u") {
                    guard let scalar = unicodeEscape() else { return nil }
                    scalars.append(scalar)
                } else {
                    guard let scalar = Self.simpleEscape(escaped) else { return nil }
                    scalars.append(scalar)
                }
                run = index
            }
            return nil
        }

        /// `\n`, `\"` and the rest of the one-letter escapes.
        private static func simpleEscape(_ byte: UInt8) -> Unicode.Scalar? {
            switch byte {
            case UInt8(ascii: "\""): "\""
            case UInt8(ascii: "\\"): "\\"
            case UInt8(ascii: "/"): "/"
            case UInt8(ascii: "b"): "\u{08}"
            case UInt8(ascii: "f"): "\u{0C}"
            case UInt8(ascii: "n"): "\n"
            case UInt8(ascii: "r"): "\r"
            case UInt8(ascii: "t"): "\t"
            default: nil
            }
        }

        private mutating func hex4() -> UInt32? {
            guard index + 4 <= bytes.count, let text = String(bytes: bytes[index ..< index + 4], encoding: .ascii),
                  text.allSatisfy(\.isHexDigit), let value = UInt32(text, radix: 16) else { return nil }
            index += 4
            return value
        }

        /// After `\u`: four hex digits, joined with a following low surrogate.
        private mutating func unicodeEscape() -> Unicode.Scalar? {
            guard let high = hex4() else { return nil }
            if (0xD800 ... 0xDBFF).contains(high) {
                guard index + 1 < bytes.count, bytes[index] == UInt8(ascii: "\\"), bytes[index + 1] == UInt8(ascii: "u") else { return nil }
                index += 2
                guard let low = hex4(), (0xDC00 ... 0xDFFF).contains(low) else { return nil }
                return Unicode.Scalar(0x10000 + ((high - 0xD800) << 10) + (low - 0xDC00))
            }
            return Unicode.Scalar(high)
        }
    }
}
