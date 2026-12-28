// SPDX-License-Identifier: MPL-2.0

import Foundation
import Testing

import PocketNutritionCore

/// Foods as the API sends them (2026-12-26), so the figures below are the ones the app shows.
private enum Foods {
    static let rice = IngredientSuggestion(
        ingredientId: "rice_white", label: "riz blanc", lang: "fr", servingG: 225, displayUnit: "g",
        typicalState: "boiled", portionMeasuredState: "cooked",
        yieldFactors: ["steamed": 2.7, "boiled": 2.7, "fried": 2.5713], productType: "ingredient",
        servingMode: "weight")
    static let tofu = IngredientSuggestion(
        ingredientId: "tofu", label: "tofu", lang: "fr", servingG: 85, displayUnit: "g", typicalState: "processed",
        portionMeasuredState: "raw", yieldFactors: ["fried": 0.73], productType: "ingredient")
    static let apple = IngredientSuggestion(
        ingredientId: "apple", label: "pomme", lang: "fr", servingG: 167, typicalState: "raw",
        portionMeasuredState: "raw", yieldFactors: ["roasted": 1.0212], productType: "ingredient",
        servingMode: "item",
        servingUnits: [ServingUnit(unit: "item", labels: [], volumeMl: 0, grams: 167)])
    static let milk = IngredientSuggestion(
        ingredientId: "milk", label: "lait", lang: "fr", servingG: 246, displayUnit: "ml", typicalState: "raw",
        portionMeasuredState: "raw", productType: "ingredient", servingMode: "volume",
        servingUnits: [ServingUnit(unit: "glass", labels: [], volumeMl: 200, grams: 206)])
    static let ratatouille = IngredientSuggestion(
        ingredientId: "off:0011900510025", label: "Ratatouille", lang: "fr", servingG: 140, typicalState: "raw",
        portionMeasuredState: "cooked", productType: "off_product")
}

private func item(
    _ text: String = "x", quantity: Double? = nil, unit: String? = nil, cooking: String? = nil,
    candidates: [RecognitionCandidate] = []
) -> RecognitionItem {
    RecognitionItem(rawText: text, quantity: quantity, unit: unit, cookingMethod: cooking, candidates: candidates)
}

@Suite("a dictated food's row")
struct SpokenRowTests {

    private func row(_ food: IngredientSuggestion, _ item: RecognitionItem) throws -> SpokenRow {
        try #require(spokenRow(item: item, suggestion: food, id: "r"))
    }

    @Test("rice with no quantity: its usual 225 g of cooked rice, the yield applied once")
    func usualRice() throws {
        let rice = try row(Foods.rice, item())
        #expect(rice.isUsualPortion)
        #expect(rice.row.quantity == 225)
        #expect(rice.row.measuredState == "cooked")
        #expect(rice.row.cookingMethod == "boiled")
        #expect(isPortionActive(rice.row, factor: 1))
        #expect(selectPortion(rice.row, factor: 1).quantity == 225)
    }

    @Test("rice said raw or fried is its usual portion, weighed that way")
    func riceSaidRawOrFried() throws {
        let raw = try row(Foods.rice, item(cooking: "raw")).row
        #expect(raw.quantity == 83)
        #expect(raw.measuredState == "raw")
        let fried = try row(Foods.rice, item(cooking: "fried")).row
        #expect(fried.quantity == 225)
        #expect(fried.measuredState == "cooked")
    }

    @Test("fried tofu with no quantity: its usual 85 g, weighed raw, fried")
    func usualFriedTofu() throws {
        let tofu = try row(Foods.tofu, item(cooking: "fried"))
        #expect(tofu.isUsualPortion)
        #expect(tofu.row.quantity == 85)
        #expect(tofu.row.measuredState == "raw")
        #expect(tofu.row.cookingMethod == "fried")
    }

    @Test("\"deux pommes\" is two apples")
    func twoApples() throws {
        let apples = try row(Foods.apple, item(quantity: 2, unit: "piece"))
        #expect(!apples.isUsualPortion)
        #expect(apples.row.quantity == 334)
        #expect(apples.row.portionFactor == 2)
    }

    @Test("\"200 g de riz\" is 200 g of cooked rice")
    func gramsOfRice() throws {
        let rice = try row(Foods.rice, item(quantity: 200, unit: "g"))
        #expect(!rice.isUsualPortion)
        #expect(rice.row.quantity == 200)
        #expect(rice.row.measuredState == "cooked")
        // Weighed raw, it converts back through the same yield.
        #expect(switchMeasuredState(rice.row, to: "raw").quantity == 74)
    }

    @Test("grams of a food whose portion is weighed raw are raw grams")
    func gramsOfTofu() throws {
        let tofu = try row(Foods.tofu, item(quantity: 120, unit: "g", cooking: "fried"))
        #expect(tofu.row.quantity == 120)
        #expect(tofu.row.measuredState == "raw")
    }

    @Test("\"300 ml de lait\" is 300 ml")
    func millilitresOfMilk() throws {
        let milk = try row(Foods.milk, item(quantity: 300, unit: "ml"))
        #expect(!milk.isUsualPortion)
        #expect(milk.row.quantity == 300)
        #expect(milk.row.unit == "ml")
    }

    @Test("grams of a food shown in millilitres stay grams")
    func gramsOfMilk() throws {
        let milk = try row(Foods.milk, item(quantity: 200, unit: "g"))
        #expect(milk.row.quantity == 200)
        #expect(milk.row.unit == "g")
        #expect(milk.row.displayUnit == "g")
    }

    @Test("millilitres of a food weighed in grams go through a unit whose volume and weight are known")
    func millilitresThroughUnit() throws {
        let oil = IngredientSuggestion(
            ingredientId: "oil", label: "huile", lang: "fr", servingG: 10, displayUnit: "g", typicalState: "raw",
            portionMeasuredState: "raw",
            servingUnits: [ServingUnit(unit: "tbsp", labels: [], volumeMl: 15, grams: 13.8)])
        #expect(try row(oil, item(quantity: 30, unit: "ml")).row.quantity == 28)
    }

    @Test("a quantity the food cannot take is as if none had been said")
    func unusableQuantity() throws {
        let unusable = [
            item(quantity: 2, unit: "piece"), item(quantity: 300, unit: "ml"), item(quantity: 3),
            item(quantity: 0, unit: "g"), item(quantity: -5, unit: "g"), item(quantity: .infinity, unit: "g"),
            item(unit: "g"),
        ]
        for spoken in unusable {
            let rice = try row(Foods.rice, spoken)
            #expect(rice.isUsualPortion)
            #expect(rice.row.quantity == 225)
        }
    }

    @Test("a cooking the app does not know is dropped")
    func unknownCooking() throws {
        for invalid in ["sauteed", "Fried", "", "cooked", "baked"] {
            #expect(try row(Foods.rice, item(cooking: invalid)).row.cookingMethod == "boiled")
        }
    }

    @Test("a product keeps its own values: no cooking, its own portion")
    func product() throws {
        let product = try row(Foods.ratatouille, item(quantity: 1, unit: "piece", cooking: "fried"))
        #expect(product.isUsualPortion)
        #expect(product.row.quantity == 140)
        #expect(product.row.cookingMethod == "raw")
        #expect(product.row.isIndustrialProduct)
    }

    @Test("a food the server says too little about has no row, nothing is invented")
    func notBuildable() {
        let noWeight = IngredientSuggestion(ingredientId: "a", label: "a", lang: "fr", typicalState: "raw")
        #expect(spokenRow(item: item(quantity: 200, unit: "g"), suggestion: noWeight, id: "r") == nil)
        let noMethod = IngredientSuggestion(
            ingredientId: "a", label: "a", lang: "fr", servingG: 100, typicalState: "cooked",
            portionMeasuredState: "cooked")
        #expect(spokenRow(item: item(), suggestion: noMethod, id: "r") == nil)
        #expect(spokenRow(item: item(cooking: "boiled"), suggestion: noMethod, id: "r")?.row.quantity == 100)
    }
}

@Suite("a dictated food added without asking")
struct SureCandidateTests {

    private func candidate(_ id: String, type: String?, exact: Bool?) -> RecognitionCandidate {
        RecognitionCandidate(ingredientId: id, name: id, score: 0.9, productType: type, exactMatch: exact)
    }

    @Test("an ingredient whose exact name was said is sure, wherever it ranks")
    func exactIngredient() {
        let choices = [
            candidate("wild_rice", type: "ingredient", exact: false),
            candidate("rice_white", type: "ingredient", exact: true),
        ]
        #expect(item(candidates: choices).sureCandidateIndex == 1)
    }

    @Test("a close name, a product, a recipe and a result that does not say are guesses")
    func guesses() {
        let guesses = [
            candidate("tofu_smoked", type: "ingredient", exact: false),
            candidate("off:0011900510025", type: "off_product", exact: true),
            candidate("off:0011900510025", type: "ingredient", exact: true),
            candidate("ratatouille", type: "recipe", exact: true),
            candidate("rice_white", type: nil, exact: true),
            candidate("rice_white", type: "ingredient", exact: nil),
        ]
        for guess in guesses { #expect(item(candidates: [guess]).sureCandidateIndex == nil) }
        #expect(item().sureCandidateIndex == nil)
    }

    @Test("the worker's fields are read, and a result without them still decodes")
    func decoding() throws {
        let json = """
        {"raw_text": "du riz", "candidates": [
          {"ingredient_id": "rice_white", "name": "riz blanc", "score": 0.95, "brand": null,
           "product_type": "ingredient", "exact_match": true},
          {"ingredient_id": "off:1", "name": "Riz", "score": 0.8, "brand": "Taureau Ailé",
           "product_type": "off_product", "exact_match": true},
          {"ingredient_id": "old", "name": "old", "score": 0.7}]}
        """
        let decoded = try JSONDecoder().decode(RecognitionItem.self, from: Data(json.utf8))
        #expect(decoded.sureCandidateIndex == 0)
        #expect(decoded.candidates[1].brand == "Taureau Ailé")
        #expect(decoded.candidates[1].isProduct)
        #expect(decoded.candidates[2].exactMatch == nil)
    }
}

@Suite("where a capture is filed")
struct RecognitionFilingTests {

    private var utc: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    /// 2026-11-02 at 13:57 UTC: lunch time.
    private let made = 1_793_577_600.0 + 13 * 3600 + 57 * 60

    private func entry(slot: MealSlot? = nil, day: String? = nil, items: Int = 0) -> RecognitionEntry {
        var entry = RecognitionEntry(localId: "e", createdAt: made, audioFile: "e.m4a", slot: slot, day: day)
        entry.result = RecognitionResult(
            transcript: "t", language: nil, items: (0..<items).map { item("\($0)") })
        return entry
    }

    @Test("dictated at 13:57 from breakfast, it is filed under breakfast of that day")
    func breakfast() {
        let filed = entry(slot: .breakfast, day: "2026-11-02")
        #expect(filed.filedSlot(calendar: utc) == .breakfast)
        #expect(filed.filedDay(calendar: utc) == "2026-11-02")
        #expect(filed.mealDate(calendar: utc) == nil)
        #expect(entry(slot: .lunch, day: "2026-11-01").mealDate(calendar: utc) == nil)
        #expect(entry(slot: .lunch, day: "2026-11-02").mealDate(calendar: utc) == Date(timeIntervalSince1970: made))
    }

    @Test("a capture from before goes by the time it was made")
    func oldEntry() throws {
        let old = #"{"version":1,"entries":[{"localId":"o","createdAt":\#(made),"audioFile":"o.m4a","state":"pendingUpload"}]}"#
        let decoded = try #require(try StoredEntries.decode(Data(old.utf8)).first)
        #expect(decoded.slot == nil)
        #expect(decoded.filedSlot(calendar: utc) == .lunch)
        #expect(decoded.filedDay(calendar: utc) == "2026-11-02")
        #expect(decoded.mealDate(calendar: utc) == Date(timeIntervalSince1970: made))
    }

    @Test("the meal, the day and the handled foods survive storage")
    func stored() throws {
        let kept = entry(slot: .breakfast, day: "2026-11-01", items: 2).handlingItem(1)
        #expect(try StoredEntries.decode(StoredEntries.encode([kept])) == [kept])
        #expect(kept.openItems == [0])
    }

    @Test("a capture is finished once each of its foods was added or ignored")
    func handling() {
        let start = entry(items: 2)
        #expect(start.openItems == [0, 1])
        #expect(start.handlingItem(0).openItems == [1])
        #expect(start.handlingItem(0).handlingItem(0) == start.handlingItem(0))
        #expect(start.handlingItem(5) == start)
        #expect(start.handlingItem(0).handlingItem(1).openItems.isEmpty)
    }

    @Test("a stored day reads back in the calendar's time zone")
    func dayStart() {
        #expect(startOfLocalDay("2026-11-02", calendar: utc) == Date(timeIntervalSince1970: 1_793_577_600))
        #expect(startOfLocalDay("nonsense", calendar: utc) == nil)
    }
}
