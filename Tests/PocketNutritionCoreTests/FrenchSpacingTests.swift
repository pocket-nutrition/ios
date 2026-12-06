// SPDX-License-Identifier: MPL-2.0

import Foundation
import Testing

import PocketNutritionCore

/// French copy sets a no-break space (U+00A0) before : ; ? ! and inside « », so a line break never leaves
/// the mark alone at the start of a line: "Erreur\u{00A0}: …", "Supprimer ce repas\u{00A0}?".
///
/// Reads the same sources as `FrenchApostropheTests`, with the same literal scanner. Android checks the
/// same rule with the same character, in `FrenchSpacingTest`.
@Suite("French spacing")
struct FrenchSpacingTests {

    @Test("the app's French strings put a no-break space before : ; ? ! and inside « »")
    func appFrenchStrings() throws {
        let literals = SwiftStringLiterals.scan(try source("App/FrStrings.swift"))
        // Guards the scanner itself: no literal with the escape would mean nothing was really checked.
        #expect(literals.filter { $0.contains("\\u{00A0}") }.count > 60)
        #expect(OrdinarySpaceBeforeMark.offending(literals).isEmpty, "\(OrdinarySpaceBeforeMark.offending(literals))")
    }

    @Test("the French permission prompts put a no-break space before : ; ? !")
    func frenchPermissionPrompts() throws {
        let table = SwiftStringLiterals.scan(try source("App/fr.lproj/InfoPlist.strings"))
        #expect(table.count >= 6)
        #expect(OrdinarySpaceBeforeMark.offending(table).isEmpty, "\(OrdinarySpaceBeforeMark.offending(table))")

        let settings = try source("PocketNutrition.xcodeproj/project.pbxproj")
            .split(separator: "\n")
            .filter { $0.contains("INFOPLIST_KEY_") }
            .flatMap { SwiftStringLiterals.scan(String($0)) }
        #expect(settings.contains { $0.contains("appareil photo") })
        #expect(OrdinarySpaceBeforeMark.offending(settings).isEmpty, "\(OrdinarySpaceBeforeMark.offending(settings))")
    }

    @Test("the report sheet's French labels put a no-break space before : ; ? !")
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
        #expect(shown.contains("ex\u{00A0}: poivre, poivre moulu"))
        #expect(OrdinarySpaceBeforeMark.offending(shown).isEmpty, "\(OrdinarySpaceBeforeMark.offending(shown))")
    }

    @Test("the check catches an ordinary space before each mark and inside « », and accepts U+00A0")
    func detectorSelfCheck() {
        let flagged = ["Erreur : x", "a ; b", "Ménopausée ?", "Oui !", "« riz", "riz »"]
        #expect(OrdinarySpaceBeforeMark.offending(flagged) == flagged)
        let accepted = [
            "Erreur\u{00A0}: x", "Erreur\\u{00A0}: x", "«\u{00A0}riz\u{00A0}»", "«\\u{00A0}riz\\u{00A0}»",
            "https://example.org", "HH:mm", "75 %",
        ]
        #expect(OrdinarySpaceBeforeMark.offending(accepted).isEmpty)
    }

    private func source(_ path: String) throws -> String {
        try String(contentsOf: VectorCorpus.repositoryRoot.appendingPathComponent(path), encoding: .utf8)
    }
}

/// An ordinary space (U+0020) right before : ; ? ! or », or right after «. Source literals may write the
/// no-break space as the `\u{00A0}` escape or as the character itself; both pass.
enum OrdinarySpaceBeforeMark {
    static func offending(_ texts: [String]) -> [String] {
        texts.filter { text in
            let chars = Array(text)
            return chars.indices.dropFirst().contains { i in
                (chars[i - 1] == " " && ":;?!»".contains(chars[i])) || (chars[i - 1] == "«" && chars[i] == " ")
            }
        }
    }
}
