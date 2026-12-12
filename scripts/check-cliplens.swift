// Run from the repo root:
//   swiftc -parse-as-library Visor/models/JSONNode.swift Visor/models/ClipLens.swift scripts/check-cliplens.swift \
//     -o /tmp/check-cliplens && /tmp/check-cliplens

import Foundation

@main
enum CheckClipLens {
    static func main() {
        checkJSON()
        checkJWT()
        checkBase64()
        checkQuery()
        checkTimestamp()
        checkColor()
        checkNothing()
        print("clip lens checks passed")
    }

    static func checkJSON() {
        let text = #"{"b": 1.50, "a": [true, null, "x\ny"], "e": {}, "u": "é😀", "n": -0.5e3}"#
        guard case let .json(node) = ClipLens.read(text) else { fatalError("JSON not read") }
        // Keys keep their order and numbers their spelling.
        precondition(node.minified == #"{"b":1.50,"a":[true,null,"x\ny"],"e":{},"u":"é😀","n":-0.5e3}"#, node.minified)
        precondition(node.pretty == """
        {
          "b": 1.50,
          "a": [
            true,
            null,
            "x\\ny"
          ],
          "e": {},
          "u": "é😀",
          "n": -0.5e3
        }
        """, node.pretty)
        precondition(node.count == 5)
        // Folding: every line once, and a folded container on one line.
        let lines = node.lines()
        precondition(lines.count == node.pretty.split(separator: "\n").count)
        precondition(Set(lines.map(\.id)).count == lines.count)
        precondition(lines.first?.content == .open(object: true) && lines.last?.content == .close(object: true))
        let folded = node.lines(collapsed: ["$/1"])
        precondition(folded.count == lines.count - 4)
        precondition(folded[2] == JSONNode.Line(id: "$/1", path: "$/1", depth: 1, key: "a", content: .folded(object: false, count: 3), comma: true))
        precondition(!folded[3].foldable) // "e": {} has nothing to unfold
        precondition(node.containerPaths(fromDepth: 1) == ["$/1"])
        precondition(node.lines(collapsed: ["$"]).count == 1)
        precondition(node.member("a")?.count == 3)
        precondition(JSONNode.parse("[1, 2,]") == nil)
        precondition(JSONNode.parse(#"{"a": 01}"#) == nil)
        precondition(JSONNode.parse(#"{"a": 1} x"#) == nil)
        precondition(JSONNode.parse(#""just a string""#) == nil)
        precondition(JSONNode.parse(#"{"a": "\x"}"#) == nil)
        precondition(JSONNode.parse(String(repeating: "[", count: 300) + String(repeating: "]", count: 300)) == nil)
        precondition(JSONNode.parse("[[]]") == .array([.array([])]))
        precondition(JSONNode.quoted("tab\there \"q\" \u{01}") == #""tab\there \"q\" \u0001""#)
        // Code with braces isn't JSON.
        precondition(ClipLens.read("{ print(1) }") == nil)
    }

    static func checkJWT() {
        // jwt.io's sample token, with exp added: {"alg":"HS256","typ":"JWT"} . {"sub":"1234567890","name":"John Doe","iat":1516239022,"exp":1916239022}
        let header = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9"
        let payload = Data(#"{"sub":"1234567890","name":"John Doe","iat":1516239022,"exp":1916239022}"#.utf8)
            .base64EncodedString().replacingOccurrences(of: "=", with: "").replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_")
        guard case let .jwt(jwt) = ClipLens.read("\(header).\(payload).SflKxwRJSMeKKF2QT4fwpMeJf36POk6yJV_adQssw5c") else { fatalError("JWT not read") }
        precondition(jwt.header.member("alg") == .string("HS256"))
        precondition(jwt.payload.member("name") == .string("John Doe"))
        precondition(jwt.expires == Date(timeIntervalSince1970: 1_916_239_022))
        precondition(jwt.issued == Date(timeIntervalSince1970: 1_516_239_022))
        precondition(jwt.notBefore == nil)
        precondition(jwt.hasSignature)
        guard case let .jwt(unsigned) = ClipLens.read("\(header).\(payload).") else { fatalError("unsigned JWT not read") }
        precondition(!unsigned.hasSignature)
        // Dotted names and versions aren't tokens.
        precondition(ClipLens.JWT("com.apple.Safari") == nil)
        precondition(ClipLens.JWT("v1.2.3") == nil)
    }

    static func checkBase64() {
        guard case let .base64(text, json) = ClipLens.read("SGVsbG8sIFZpc29yIQ==") else { fatalError("Base64 not read") }
        precondition(text == "Hello, Visor!")
        precondition(json == nil)
        guard case let .base64(_, inner) = ClipLens.read(Data(#"{"ok":true}"#.utf8).base64EncodedString()) else { fatalError("Base64 JSON not read") }
        precondition(inner == .object([JSONNode.Member(key: "ok", value: .bool(true))]))
        // URL-safe, unpadded.
        precondition(ClipLens.base64Text("aGk_Pz8-Pj4") == "hi???>>>")
        // Words, hashes and ids that only look like Base64.
        precondition(ClipLens.read("Recommendation") == nil)
        precondition(ClipLens.read("3c844eff48e5402082ac0a0df92c796fa115e719") == nil)
        precondition(ClipLens.read("12345678") == nil)
        precondition(ClipLens.read("abc=def=") == nil)
    }

    static func checkQuery() {
        guard case let .query(link) = ClipLens.read("https://example.com/search?q=swift+ui&redirect=https%3A%2F%2Fa.b%2Fc&empty#top") else {
            fatalError("link query not read")
        }
        precondition(link.base == "example.com/search")
        precondition(link.items.map(\.name) == ["q", "redirect", "empty"])
        precondition(link.items.map(\.value) == ["swift ui", "https://a.b/c", ""])
        guard case let .query(bare) = ClipLens.read("utm_source=mail&utm_medium=email") else { fatalError("bare query not read") }
        precondition(bare.base == nil && bare.items.count == 2)
        guard case let .query(marked) = ClipLens.read("?id=7") else { fatalError("? query not read") }
        precondition(marked.items == [ClipLens.Query.Item(id: 0, name: "id", value: "7")])
        precondition(ClipLens.read("https://example.com/docs") == nil)
        precondition(ClipLens.read("x=1") == nil)
        precondition(ClipLens.read("a = 1 & b = 2") == nil)
    }

    static func checkTimestamp() {
        precondition(ClipLens.read("1734090000") == .timestamp(Date(timeIntervalSince1970: 1_734_090_000), milliseconds: false))
        precondition(ClipLens.read("1734090000123") == .timestamp(Date(timeIntervalSince1970: 1_734_090_000.123), milliseconds: true))
        precondition(ClipLens.read("1734090000.5") == .timestamp(Date(timeIntervalSince1970: 1_734_090_000.5), milliseconds: false))
        precondition(ClipLens.read("9876543210") == nil) // past 2100
        precondition(ClipLens.read("0123456789") == nil) // 1973
        precondition(ClipLens.read("12345") == nil)
    }

    static func checkColor() {
        guard case let .color(blue) = ClipLens.read("#1e90ff") else { fatalError("color not read") }
        precondition(blue.hex == "#1E90FF")
        precondition(blue.rgb == "rgb(30, 144, 255)")
        precondition(blue.hsl == "hsl(210, 100%, 56%)", blue.hsl)
        guard case let .color(short) = ClipLens.read("#f00") else { fatalError("short color not read") }
        precondition(short.hex == "#FF0000" && short.hsl == "hsl(0, 100%, 50%)")
        guard case let .color(clear) = ClipLens.read("#00000080") else { fatalError("alpha color not read") }
        precondition(clear.hex == "#00000080")
        precondition(clear.rgb == "rgba(0, 0, 0, 0.5)", clear.rgb)
        precondition(clear.hsl == "hsla(0, 0%, 0%, 0.5)", clear.hsl)
        guard case let .color(gray) = ClipLens.read("#808080") else { fatalError("gray not read") }
        precondition(gray.hsl == "hsl(0, 0%, 50%)", gray.hsl)
        precondition(ClipLens.read("#12345") == nil)
        precondition(ClipLens.read("#ggg") == nil)
    }

    static func checkNothing() {
        precondition(ClipLens.read("Meet at the cafe tomorrow, then call Sam.") == nil)
        precondition(ClipLens.read("") == nil)
        precondition(ClipLens.read("hello") == nil)
    }
}
