// Run from the repo root:
//   swiftc -parse-as-library Visor/managers/MusicAirPlay.swift Visor/helpers/AppleScriptHelper.swift scripts/check-airplay-quote.swift \
//     -o /tmp/check-airplay-quote && /tmp/check-airplay-quote

import Foundation

@main
enum CheckAirPlayQuote {
    static func main() {
        // A name off the network must come back out of AppleScript as the same text, never as code.
        let names = ["Hall Speaker", "Rohit's Macbook Air", "a\" & (do shell script \"touch /tmp/pwned\") & \"", "back\\slash\\", "tab\there"]
        for name in names {
            var error: NSDictionary?
            let result = NSAppleScript(source: "return " + MusicAirPlay.quoted(name))?.executeAndReturnError(&error)
            precondition(error == nil, "\(name): \(String(describing: error))")
            precondition(result?.stringValue == name, "\(name) came back as \(result?.stringValue ?? "nil")")
        }
        precondition(!FileManager.default.fileExists(atPath: "/tmp/pwned"))
        print("check-airplay-quote: ok")
    }
}
