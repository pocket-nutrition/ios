// SPDX-License-Identifier: MPL-2.0

import Foundation
import Testing

import PocketNutritionCore

/// The recognition copy is the deck's, word for word, and the closed message's last sentence points at real
/// labels. Both are easy to lose: a "tidy" rewording here, or a renamed setting that leaves the path pointing
/// at nothing. The app target cannot be imported on Linux, so its copy is read as source, as
/// `FrenchApostropheTests` does.
@Suite("Recognition notice")
struct RecognitionNoticeTests {

    /// Only the title is still shown: it heads the closed message's dialog.
    @Test("the notice's title is the deck's, in both languages", arguments: ["fr", "en"])
    func matchesDeck(lang: String) throws {
        try expectDeck("recognitionNotice", [("title", "recognitionNoticeTitle")], lang: lang)
    }

    /// The deprecated body, short line and info label must not come back into the app.
    @Test("the deprecated notice text is gone from the app", arguments: ["fr", "en"])
    func deprecatedNoticeGone(lang: String) throws {
        let source = try appSource(lang)
        for property in ["recognitionNoticeBody", "recognitionNoticeShort", "recognitionNoticeMoreA11y"] {
            #expect(!source.contains("let \(property) ="), "\(property) (\(lang))")
        }
    }

    /// The server card's labels stay the deck's. The section's title and body were deprecated in contracts
    /// 2.26.0 (the recognition screen of Settings › Serveurs replaced it) and must not come back.
    @Test("the server card's labels are the deck's, in both languages", arguments: ["fr", "en"])
    func settingsMatchDeck(lang: String) throws {
        try expectDeck("recognitionServer", [
            ("aboutTitle", "recognitionServerAboutTitle"), ("privacyPolicy", "recognitionServerPrivacyPolicy"),
            ("version", "recognitionServerVersionTemplate"),
        ], lang: lang)
        let source = try appSource(lang)
        for property in ["recognitionSettingsTitle", "recognitionSettingsBody"] {
            #expect(!source.contains("let \(property) ="), "\(property) (\(lang))")
        }
    }

    /// Settings › Serveurs, word for word, with the vault's name.
    @Test("the servers screens are the deck's, in both languages", arguments: ["fr", "en"])
    func serversMatchDeck(lang: String) throws {
        let keys = [
            "title", "summaryOfficial", "summaryCustom", "summaryWhat", "nutritionTitle", "nutritionSubtitle",
            "nutritionBody", "recognitionTitle", "recognitionSubtitle", "vaultSubtitle", "statusOfficial",
            "statusCustom", "statusVaultOff", "statusVaultOn", "statusVaultLocked", "activateVault", "howTitle",
            "howStep1", "howStep2", "howStep3", "otherServer", "otherServerHint", "otherServerHintNutrition",
            "ownServerTrustHint", "addressLabel", "apiKeyLabel", "keyKeepHint", "save", "useAddress",
            "backToOfficial", "addressInvalid", "addressInvalidNutrition", "keySaveFailed",
        ]
        var pairs = keys.map { ($0, "servers" + $0.prefix(1).uppercased() + $0.dropFirst()) }
        pairs.append(("cardFrom", "serversCardFromTemplate"))
        try expectDeck("servers", pairs, lang: lang)
        try expectDeck("vault", [("title", "vaultTitle")], lang: lang)
        try expectDeck("addScreen", [("vaultLine", "addVaultLine"), ("lockedA11y", "addLockedA11y")], lang: lang)
    }

    /// The app-only copies of what is now in the deck are gone, so nothing can drift from it.
    @Test("the app-only server strings are gone", arguments: ["fr", "en"])
    func appOnlyServerStringsGone(lang: String) throws {
        let source = try appSource(lang)
        let gone = [
            "aboutServerTitle", "aboutServerBody", "aboutServerApply", "aboutServerReset", "aboutServerInvalid",
            "recognitionServerLabel", "recognitionKeyLabel", "recognitionKeySavedPlaceholder", "recognitionSave",
            "recognitionInvalidURL", "recognitionSaveFailed", "recognitionKeyRequiredForNewHost", "recognitionClear",
            "recognitionMissingKey",
            // Unused since a save to another host drops the stored key instead of asking for it again.
            "serversKeyRequiredForNewHost",
        ]
        for property in gone {
            #expect(!source.contains("let \(property) ="), "\(property) (\(lang))")
        }
    }

    @Test("the server message card is the deck's, in both languages", arguments: ["fr", "en"])
    func serverNoticeMatchesDeck(lang: String) throws {
        try expectDeck("serverNotice", [
            ("from", "serverNoticeFromTemplate"), ("readMore", "serverNoticeReadMore"),
            ("showLess", "serverNoticeShowLess"), ("dismiss", "serverNoticeDismiss"),
            ("learnMore", "serverNoticeLearnMore"),
        ], lang: lang)
    }

    @Test("the link confirmation is the deck's, in both languages", arguments: ["fr", "en"])
    func openLinkMatchesDeck(lang: String) throws {
        try expectDeck("openLink", [
            ("title", "openLinkTitle"), ("body", "openLinkBodyTemplate"),
            ("cancel", "openLinkCancel"), ("open", "openLinkOpen"),
        ], lang: lang)
    }

    /// The allow-list's refusal is the owner's wording too, and ends on the same path.
    @Test("the closed message is the deck's and its path names real labels", arguments: ["fr", "en"])
    func closedMatchesDeck(lang: String) throws {
        let source = try appSource(lang)
        let closed = try #require(try deck()["recognitionClosed"] as? [String: Any])
        let entry = try #require(closed["body"] as? [String: Any])
        let body = try value(of: "recognitionClosedBody", in: source)
        #expect(body == (try #require(entry[lang] as? String)))
        // A no-break space before each ›, in both languages (contract 2.26.1), so the path never breaks before one.
        let path = try [value(of: "tabSettings", in: source), value(of: "serversTitle", in: source),
                        value(of: "serversRecognitionTitle", in: source)].joined(separator: "\u{00A0}› ") + "."
        #expect(body.hasSuffix(path))
    }

    private func expectDeck(_ group: String, _ pairs: [(String, String)], lang: String) throws {
        let source = try appSource(lang)
        let entries = try #require(try deck()[group] as? [String: Any])
        for (key, property) in pairs {
            let entry = try #require(entries[key] as? [String: Any], "\(group).\(key)")
            let expected = try #require(entry[lang] as? String)
            #expect(try value(of: property, in: source) == expected, "\(group).\(key) (\(lang))")
        }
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
