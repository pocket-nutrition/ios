// SPDX-License-Identifier: MPL-2.0

import Foundation
import Testing

import PocketNutritionCore

/// The report sheet is shown in English to English users, so every French label and placeholder of the
/// catalog needs its English twin, and that twin must be the deck's own `en` / `placeholderEn`.
@Suite("feedback catalog in English")
struct FeedbackCatalogEnglishTests {

    @Test("every label and placeholder shown in the sheet has an English version")
    func everyShownTextHasAnEnglishVersion() {
        var shown: [String] = []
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
        shown += FeedbackCatalog.foodGroups.map(\.label)
        let missing = shown.filter { FeedbackCatalog.english[$0] == nil }
        #expect(missing.isEmpty, "no English for: \(missing)")
    }

    @Test("the English table is the deck's, entry for entry")
    func englishTableMatchesTheDeck() throws {
        let url = VectorCorpus.repositoryRoot.appendingPathComponent("contract/data/strings/fr.json")
        let deck = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any]
        let catalog = (deck?["feedback"] as? [String: Any])?["catalog"]
        var pairs: [String: String] = [:]
        // The deck still writes French elisions with a straight apostrophe and an ordinary space before
        // a colon; the app uses ’ and a no-break space (see FrenchApostropheTests, FrenchSpacingTests), so
        // the deck's French is compared in that form.
        func typographic(_ fr: String) -> String {
            fr.replacingOccurrences(of: "'", with: "’").replacingOccurrences(of: " :", with: "\u{00A0}:")
        }
        func walk(_ node: Any?) {
            if let dict = node as? [String: Any] {
                if let fr = dict["fr"] as? String, let en = dict["en"] as? String { pairs[typographic(fr)] = en }
                if let fr = dict["placeholder"] as? String, let en = dict["placeholderEn"] as? String {
                    pairs[typographic(fr)] = en
                }
                dict.filter { $0.key != "$comment" }.values.forEach(walk)
            } else if let list = node as? [Any] {
                list.forEach(walk)
            }
        }
        walk(catalog)
        #expect(!pairs.isEmpty, "the deck's feedback catalog carries no English")
        #expect(FeedbackCatalog.english == pairs)
    }
}
