// SPDX-License-Identifier: MPL-2.0

import Foundation
import Testing

import PocketNutritionCore

/// A food may not know its energy, protein, fat or carbohydrate: null in the API's answer, null in the saved
/// record, and a sum with it is a minimum. Android has the same cases (`UnknownMacrosTest`).
@Suite("unknown energy and macros")
struct UnknownMacrosTests {

    private typealias Totals = MealRecordPayload.Totals

    private func item(_ id: String, macros: MealRecordPayload.Totals?, available: Bool? = nil) -> MealRecordPayload.Item {
        .init(
            id: id, ingredientId: "ing-\(id)", label: id, quantityG: 100, cookingMethod: "raw", measuredState: "raw",
            available: available, macros: macros)
    }

    private let quick = MealRecordPayload.Item(
        id: "q", ingredientId: nil, label: "350 kcal", quantityG: 0, cookingMethod: "", measuredState: "", energyKcal: 350)

    /// Tripel Karmeliet: Open Food Facts publishes its energy only.
    private let beer = MealRecordPayload.Totals(energyKcal: 570, proteinG: nil, carbohydratesG: nil, fatG: nil)
    private let rice = MealRecordPayload.Totals(energyKcal: 236, proteinG: 5, carbohydratesG: 52, fatG: 0)

    private func record(
        _ item: MealRecordPayload.Item, totals: MealRecordPayload.Totals, nutrients: NutrientTotals?, pending: Bool? = nil
    ) -> MealRecordPayload {
        .init(
            id: "m-\(item.id)", savedAt: 1, updatedAt: 1, items: [item], totals: totals, slot: "lunch",
            nutrients: nutrients, pending: pending)
    }

    private func answered(_ id: String, _ macros: MealRecordPayload.Totals, _ nutrients: [String: Double]) throws -> MealRecordPayload {
        let pending = record(item(id, macros: nil), totals: .unknown, nutrients: nil, pending: true)
        return try #require(answering(
            pending, with: [FoodAnswer(isAvailable: true, macros: macros, nutrients: NutrientTotals(nutrients))], updatedAt: 2))
    }

    @Test("the server's nulls are saved as null, written as null and read back")
    func savedAndReadBack() throws {
        let meal = try answered("beer", beer, ["energyKcal": 570, "alcoholG": 49.7])
        #expect(meal.items[0].macros == beer)
        #expect(meal.totals == beer)

        let data = try encodeMealRecord(meal)
        let json = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let totals = try #require(json["totals"] as? [String: Any])
        #expect(totals["energy_kcal"] as? Double == 570)
        #expect(totals["protein_g"] is NSNull, "written as null, not left out and not 0")
        #expect(try decodeMealRecord(data, expectedId: meal.id) == meal)
    }

    @Test("a record with a missing key reads like null")
    func absentKey() throws {
        let json = #"{"v":2,"id":"m","saved_at":1,"updated_at":1,"items":[],"totals":{"energy_kcal":12}}"#
        let meal = try decodeMealRecord(Data(json.utf8), expectedId: "m")
        #expect(meal.totals == Totals(energyKcal: 12, proteinG: nil, carbohydratesG: nil, fatG: nil))
    }

    @Test("a sum with a food that lacks the value is a minimum, for energy, macros and any other nutrient")
    func sums() throws {
        let meals = [
            try answered("beer", beer, ["energyKcal": 570, "alcoholG": 49.7]),
            try answered("rice", rice, ["energyKcal": 236, "proteinG": 5, "carbohydratesG": 52, "fatG": 0, "ironMg": 0.4]),
        ]
        #expect(nutrientSum("energyKcal", over: meals) == NutrientSum(total: 806, minimum: false))
        #expect(nutrientSum("proteinG", over: meals) == NutrientSum(total: 5, minimum: true))
        #expect(nutrientSum("fatG", over: meals) == NutrientSum(total: 0, minimum: true))
        #expect(nutrientSum("ironMg", over: meals) == NutrientSum(total: 0.4, minimum: true))
        #expect(nutrientSum("zincMg", over: meals) == NutrientSum(total: nil, minimum: false))
        #expect(nutrientSum("proteinG", over: []) == NutrientSum(total: 0, minimum: false))
    }

    @Test("a quick add knows its energy only, also one saved with zeros by an older version")
    func quickAdd() {
        let old = record(quick, totals: .init(energyKcal: 350, proteinG: 0, carbohydratesG: 0, fatG: 0), nutrients: nil)
        #expect(recordTotals(old) == Totals(energyKcal: 350, proteinG: nil, carbohydratesG: nil, fatG: nil))
        #expect(nutrientSum("proteinG", over: [old]).total == nil)
        let added = addingFoods([quick], to: .lunch, savedAt: 1, now: 1, newId: { "n" }).upserts[0]
        #expect(added.totals == Totals(energyKcal: 350, proteinG: nil, carbohydratesG: nil, fatG: nil))
    }

    @Test("an unavailable food knows nothing: it makes the sum a minimum")
    func unavailable() {
        let off = record(item("x", macros: nil, available: false), totals: .zero, nutrients: .empty)
        let known = record(item("rice", macros: rice), totals: rice, nutrients: NutrientTotals(["energyKcal": 236]))
        #expect(recordTotals(off) == .unknown)
        #expect(nutrientSum("energyKcal", over: [off, known]) == NutrientSum(total: 236, minimum: true))
        #expect(nutrientSum("energyKcal", over: [off]) == NutrientSum(total: nil, minimum: false))
    }

    @Test("a food waiting for its figures stays out of the sums, old zeros included")
    func awaiting() {
        let known = record(item("rice", macros: rice), totals: rice, nutrients: NutrientTotals(["energyKcal": 236]))
        for totals in [Totals.unknown, .zero] {
            let waiting = record(item("w", macros: nil), totals: totals, nutrients: nil, pending: true)
            #expect(isAwaitingFigures(waiting))
            #expect(nutrientSum("energyKcal", over: [known, waiting]) == NutrientSum(total: 236, minimum: false))
            #expect(nutrientSum("energyKcal", over: [waiting]) == NutrientSum(total: nil, minimum: false))
            #expect(journalNutrients([known, waiting]).count == 1)
        }
    }

    @Test("a food is noted incomplete only when energy, protein, fat or carbohydrate is missing")
    func incompleteNote() {
        #expect(hasIncompleteFigures(item("beer", macros: beer)))
        #expect(!hasIncompleteFigures(item("rice", macros: rice)))
        #expect(!hasIncompleteFigures(quick))
        #expect(!hasIncompleteFigures(item("x", macros: nil, available: false)))
        #expect(!hasIncompleteFigures(item("old", macros: nil)), "a meal saved before per-food figures says nothing")
    }

    @Test("taking a food out of a meal keeps the unknowns unknown")
    func removing() throws {
        let meal = MealRecordPayload(
            id: "m", savedAt: 1, updatedAt: 1, items: [item("beer", macros: beer), item("rice", macros: rice)],
            totals: beer + rice, slot: "lunch", nutrients: nil)
        #expect(meal.totals == Totals(energyKcal: 806, proteinG: 5, carbohydratesG: 52, fatG: 0))
        #expect(try #require(removingFood("rice", from: meal, now: 2)).upserts[0].totals == beer)
    }

    @Test("the key figure marks what was eaten and what is past the target, never what is left")
    func keyFigure() {
        func texts(_ eaten: NutrientSum, target: Double?) -> [String] {
            let t = kcalFigureTexts(kcalFigure(consumedKcal: eaten.total ?? 0, targetKcal: target), eaten: eaten, lang: "fr")
            return [t.kcal, t.consumed]
        }
        let least = NutrientSum(total: 1215, minimum: true)
        #expect(texts(least, target: 2100) == ["885", "≥\u{00A0}1\u{202F}215"] || texts(least, target: 2100) == ["885", "≥\u{00A0}1\u{00A0}215"])
        #expect(texts(least, target: 1115)[0] == "≥\u{00A0}100")
        #expect(texts(least, target: nil)[0] == texts(least, target: nil)[1])
        #expect(texts(NutrientSum(total: 885, minimum: false), target: nil) == ["885", "885"])
        #expect(texts(NutrientSum(total: nil, minimum: false), target: 2100) == ["—", "—"])
    }

    @Test("energy sums from the records' own totals")
    func energy() throws {
        let known = record(item("rice", macros: rice), totals: rice, nutrients: nil)
        let noEnergy = record(item("x", macros: .init(energyKcal: nil, proteinG: 1, carbohydratesG: 1, fatG: 1)),
                              totals: .init(energyKcal: nil, proteinG: 1, carbohydratesG: 1, fatG: 1), nutrients: nil)
        #expect(energySum(over: [known, noEnergy]) == NutrientSum(total: 236, minimum: true))
        #expect(energySum(over: [noEnergy]).total == nil)
        #expect(energySum(over: []) == NutrientSum(total: 0, minimum: false))
        let waiting = record(item("w", macros: nil), totals: .zero, nutrients: nil, pending: true)
        #expect(energySum(over: [waiting]).total == nil)
        #expect(energySum(over: [known, waiting]) == NutrientSum(total: 236, minimum: false))
    }
}
