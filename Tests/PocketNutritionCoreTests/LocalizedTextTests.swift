// SPDX-License-Identifier: MPL-2.0

import Testing

@testable import PocketNutritionCore

/// A food shown in a language that Knowledge or the deck does not cover yet.
@Suite("Languages without a translation")
struct LocalizedTextTests {
    private let french = LocalizedText(lang: "fr", text: "cuillère")
    private let english = LocalizedText(lang: "en", text: "spoon")
    private let spanish = LocalizedText(lang: "es", text: "cuchara")
    private let german = LocalizedText(lang: "de", text: "Löffel")

    @Test("the language asked for, then English, then French, then whatever there is")
    func fallbackOrder() {
        #expect(pickLocalized([french, english, german], preferring: "de") == "Löffel")
        #expect(pickLocalized([french, english], preferring: "de") == "spoon")
        #expect(pickLocalized([spanish, french], preferring: "de") == "cuillère")
        #expect(pickLocalized([spanish], preferring: "de") == "cuchara")
        #expect(pickLocalized([], preferring: "de") == nil)
        #expect(pickLocalized([english, french], preferring: "fr") == "cuillère")
    }

    @Test("a label takes the plural of its own language, not of the app")
    func pluralOfTheLabel() {
        #expect(pluralize(english, count: 1.5) == "spoons")
        #expect(pluralize(french, count: 1.5) == "cuillère")
        #expect(pluralize(french, count: 2) == "cuillères")
        #expect(pluralize(german, count: 2) == "Löffel", "a language without a rule keeps the label")
    }

    @Test("a step in a German app, with a label in English or in French")
    func stepLabelInGerman() {
        let unit = { (labels: [LocalizedText]) in ServingUnit(unit: "spoon", labels: labels, volumeMl: 15, grams: 15) }
        #expect(stepLabel(.unit(unit: unit([english, french]), count: 2), lang: "de") == "2 spoons")
        #expect(stepLabel(.unit(unit: unit([french]), count: 2), lang: "de") == "2 cuillères")
        #expect(stepLabel(.unit(unit: unit([german]), count: 2), lang: "de") == "2 Löffel")
    }

    @Test("the generic portion follows its own language too")
    func portionInGerman() {
        let context = QuantityContext(servingMode: nil, itemUnitG: nil, itemLabel: nil, portionG: 100, displayUnit: "g")
        let shown = describeQuantity(currentG: 230, anchors: [], context: context, lang: "de")
        #expect(shown.primary == "≈ 2,3 servings")
    }

    @Test("numbers use the separators of the language")
    func numbers() {
        #expect(formatNumber(1.5, lang: "de") == "1,5")
        #expect(formatNumber(1200, lang: "de") == "1200")
        #expect(formatGroupedNumber(1200, lang: "de") == "1.200")
        #expect(formatGroupedNumber(1200, lang: "en") == "1,200")
    }
}
