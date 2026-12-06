// SPDX-License-Identifier: MPL-2.0

import Foundation
import Testing

import PocketNutritionCore

/// The photo and voice recognition notice (website#229) is the owner's wording, word for word, and its last
/// sentence points at real labels. Both are easy to lose: a "tidy" rewording here, or a renamed setting that
/// leaves the path pointing at nothing. The app target cannot be imported on Linux, so its copy is read as
/// source, as `FrenchApostropheTests` does.
@Suite("Recognition notice")
struct RecognitionNoticeTests {

    @Test("the app's notice is the deck's, in both languages", arguments: ["fr", "en"])
    func matchesDeck(lang: String) throws {
        let source = try appSource(lang)
        let notice = try #require(try deck()["recognitionNotice"] as? [String: Any])
        for (key, property) in [
            ("title", "recognitionNoticeTitle"), ("body", "recognitionNoticeBody"),
            ("short", "recognitionNoticeShort"), ("moreA11y", "recognitionNoticeMoreA11y"),
        ] {
            let entry = try #require(notice[key] as? [String: Any])
            let expected = try #require(entry[lang] as? String)
            #expect(try value(of: property, in: source) == expected, "recognitionNotice.\(key) (\(lang))")
        }
    }

    /// Photos and recordings both go to this server (website#231), so the section's copy lives in the deck too.
    @Test("the recognition server section is the deck's, in both languages", arguments: ["fr", "en"])
    func settingsMatchDeck(lang: String) throws {
        let source = try appSource(lang)
        let server = try #require(try deck()["recognitionServer"] as? [String: Any])
        for (key, property) in [("title", "recognitionSettingsTitle"), ("body", "recognitionSettingsBody")] {
            let entry = try #require(server[key] as? [String: Any])
            let expected = try #require(entry[lang] as? String)
            #expect(try value(of: property, in: source) == expected, "recognitionServer.\(key) (\(lang))")
        }
    }

    /// The allow-list's refusal (website#232) is the owner's wording too, and ends on the same path.
    @Test("the closed message is the deck's and its path names real labels", arguments: ["fr", "en"])
    func closedMatchesDeck(lang: String) throws {
        let source = try appSource(lang)
        let closed = try #require(try deck()["recognitionClosed"] as? [String: Any])
        let entry = try #require(closed["body"] as? [String: Any])
        let body = try value(of: "recognitionClosedBody", in: source)
        #expect(body == (try #require(entry[lang] as? String)))
        let path = try value(of: "tabSettings", in: source) + "\u{00A0}› "
            + value(of: "recognitionSettingsTitle", in: source) + "."
        #expect(body.hasSuffix(path))
    }

    @Test("the body's path names the settings tab and the recognition server section", arguments: ["fr", "en"])
    func pathNamesRealLabels(lang: String) throws {
        let source = try appSource(lang)
        let path = try value(of: "tabSettings", in: source) + "\u{00A0}› "
            + value(of: "recognitionSettingsTitle", in: source) + "."
        #expect(try value(of: "recognitionNoticeBody", in: source).hasSuffix(path))
    }

    /// The string a `let name = "…" + "…"` declaration holds, escapes resolved. Interpolations are not
    /// supported, and none of the properties read here has one.
    private func value(of name: String, in source: String) throws -> String {
        let start = try #require(source.range(of: "    let \(name) = "))
        let rest = source[start.upperBound...]
        let end = rest.range(of: "\n    let ")?.lowerBound ?? rest.endIndex
        let literals = SwiftStringLiterals.scan(String(rest[..<end]))
        return unescape(literals.joined())
    }

    private func unescape(_ text: String) -> String {
        var result = ""
        var rest = Substring(text)
        while let slash = rest.range(of: "\\u{") {
            result += rest[..<slash.lowerBound]
            let tail = rest[slash.upperBound...]
            guard let close = tail.firstIndex(of: "}"),
                  let code = UInt32(tail[..<close], radix: 16), let scalar = Unicode.Scalar(code)
            else { result += "\\u{"; rest = tail; continue }
            result.unicodeScalars.append(scalar)
            rest = tail[tail.index(after: close)...]
        }
        return result + rest
    }

    private func appSource(_ lang: String) throws -> String {
        let file = lang == "fr" ? "App/FrStrings.swift" : "App/EnStrings.swift"
        return try String(contentsOf: VectorCorpus.repositoryRoot.appendingPathComponent(file), encoding: .utf8)
    }

    private func deck() throws -> [String: Any] {
        let url = VectorCorpus.repositoryRoot.appendingPathComponent("contract/data/strings/fr.json")
        return try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
    }
}
