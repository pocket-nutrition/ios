// SPDX-License-Identifier: MPL-2.0

import Testing

import PocketNutritionCore
import PocketNutritionStrings

/// The report sheet takes its words from the deck: a few of them, to prove each kind of label is wired to its
/// own entry. That every entry exists is the compiler's work.
@Suite("Report sheet texts")
struct ReportCatalogTextsTests {

    private func texts(_ lang: String) -> [String] {
        let deck = AppTexts(language: lang)
        var shown = FeedbackCatalog.foodGroups.map { deck[keyPath: $0.label] }
        for category in FeedbackCatalog.categories {
            shown.append(deck[keyPath: category.label])
            for error in category.errors {
                shown.append(deck[keyPath: error.label])
                switch error.input {
                case .select(let options): shown += options.map { deck[keyPath: $0.label] }
                case .text(let placeholder): if let placeholder { shown.append(deck[keyPath: placeholder]) }
                case .number, .numberUnit: break
                }
            }
        }
        return shown
    }

    @Test("French and English each show their own words")
    func bothLanguages() {
        #expect(texts("fr").contains("ex\u{00A0}: poivre, poivre moulu"))
        #expect(texts("en").count == texts("fr").count)
        #expect(!texts("en").contains("ex\u{00A0}: poivre, poivre moulu"))
    }

    @Test("a category's errors do not share a label")
    func labelsAreDistinct() {
        for category in FeedbackCatalog.categories {
            #expect(Set(category.errors.map(\.label)).count == category.errors.count, "\(category.code)")
        }
    }
}
