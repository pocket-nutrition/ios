// SPDX-License-Identifier: MPL-2.0

import Foundation
import Testing

import PocketNutritionCore

/// French copy uses the typographic apostrophe ’ ("d’un coup"), never the straight one ("d'un coup").
///
/// Most of the French copy lives in the app target, which this Linux-built package cannot import, so
/// those files are read as source from the checkout (the same `#filePath` route the corpus takes) and
/// only the text of their string literals is checked: comments are free to say "the app's".
@Suite("French apostrophes")
struct FrenchApostropheTests {

    @Test("the app's French strings use ’")
    func appFrenchStrings() throws {
        let literals = SwiftStringLiterals.scan(try source("App/FrStrings.swift"))
        // Guards the scanner itself: a scanner that found nothing would pass every check below.
        #expect(literals.count > 300)
        #expect(literals.contains { $0.contains("d’un coup") })
        #expect(StraightApostrophe.offending(literals).isEmpty, "\(StraightApostrophe.offending(literals))")
    }

    @Test("the French permission prompts use ’")
    func frenchPermissionPrompts() throws {
        let table = SwiftStringLiterals.scan(try source("App/fr.lproj/InfoPlist.strings"))
        #expect(table.count >= 6)
        #expect(StraightApostrophe.offending(table).isEmpty, "\(StraightApostrophe.offending(table))")

        // The French originals are also the INFOPLIST_KEY_* build settings (development language).
        let settings = try source("PocketNutrition.xcodeproj/project.pbxproj")
            .split(separator: "\n")
            .filter { $0.contains("INFOPLIST_KEY_") }
            .flatMap { SwiftStringLiterals.scan(String($0)) }
        #expect(settings.contains { $0.contains("appareil photo") })
        #expect(StraightApostrophe.offending(settings).isEmpty, "\(StraightApostrophe.offending(settings))")
    }

    @Test("the report sheet's French labels use ’")
    func feedbackCatalogLabels() {
        var shown: [String] = FeedbackCatalog.foodGroups.map(\.label)
        for category in FeedbackCatalog.categories {
            shown.append(category.label)
            for error in category.errors {
                shown.append(error.label)
                switch error.input {
                case .select(let options): shown += options.map(\.label)
                case .text(let placeholder): if let placeholder { shown.append(placeholder) }
                case .number, .numberUnit: break
                }
            }
        }
        shown += FeedbackCatalog.english.keys
        #expect(StraightApostrophe.offending(shown).isEmpty, "\(StraightApostrophe.offending(shown))")
    }

    @Test("the check catches a straight apostrophe and ignores comments and ’")
    func detectorSelfCheck() {
        let sample = """
        // the app's comment
        let a = "Plusieurs aliments d'un coup"
        let b = "Changer l’heure"
        func c(_ n: Int) -> String { "\\(n) aujourd'hui \\(n > 1 ? "s" : "")" }
        """
        let literals = SwiftStringLiterals.scan(sample)
        #expect(StraightApostrophe.offending(literals) == ["Plusieurs aliments d'un coup", " aujourd'hui "])
        #expect(literals.contains("s"))
    }

    private func source(_ path: String) throws -> String {
        try String(contentsOf: VectorCorpus.repositoryRoot.appendingPathComponent(path), encoding: .utf8)
    }
}

/// A straight apostrophe between two letters: an elision typed with the wrong character.
enum StraightApostrophe {
    static func offending(_ texts: [String]) -> [String] {
        texts.filter { text in
            let chars = Array(text)
            return chars.indices.dropFirst().dropLast().contains { i in
                chars[i] == "'" && chars[i - 1].isLetter && chars[i + 1].isLetter
            }
        }
    }
}

/// The text of every string literal in Swift-like source (also fits `.strings` files and pbxproj
/// lines), skipping `//` and `/* */` comments. Interpolated code is not text, but string literals
/// nested inside an interpolation are scanned too. Raw strings (`#"…"#`) are not handled: none of the
/// scanned files use them.
enum SwiftStringLiterals {
    static func scan(_ source: String) -> [String] {
        var scanner = Scanner(chars: Array(source))
        scanner.scanCode(insideInterpolation: false)
        return scanner.literals
    }

    private struct Scanner {
        let chars: [Character]
        var index = 0
        var literals: [String] = []

        func peek(_ offset: Int) -> Character? {
            index + offset < chars.count ? chars[index + offset] : nil
        }

        mutating func scanCode(insideInterpolation: Bool) {
            var depth = 0
            while index < chars.count {
                let char = chars[index]
                if char == "/", peek(1) == "/" {
                    while index < chars.count, chars[index] != "\n" { index += 1 }
                } else if char == "/", peek(1) == "*" {
                    index += 2
                    while index < chars.count, !(chars[index] == "*" && peek(1) == "/") { index += 1 }
                    index += 2
                } else if char == "\"" {
                    scanString()
                } else {
                    if char == "(" { depth += 1 }
                    if char == ")" {
                        if depth == 0, insideInterpolation { index += 1; return }
                        depth -= 1
                    }
                    index += 1
                }
            }
        }

        mutating func scanString() {
            let multiline = peek(1) == "\"" && peek(2) == "\""
            index += multiline ? 3 : 1
            var text = ""
            while index < chars.count {
                let char = chars[index]
                if char == "\\", peek(1) == "(" {
                    literals.append(text)
                    text = ""
                    index += 2
                    scanCode(insideInterpolation: true)
                } else if char == "\\" {
                    text.append(char)
                    if let next = peek(1) { text.append(next) }
                    index += 2
                } else if char == "\"", !multiline || (peek(1) == "\"" && peek(2) == "\"") {
                    index += multiline ? 3 : 1
                    break
                } else {
                    text.append(char)
                    index += 1
                }
            }
            literals.append(text)
        }
    }
}
