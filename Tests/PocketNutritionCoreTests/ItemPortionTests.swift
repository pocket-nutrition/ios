// SPDX-License-Identifier: MPL-2.0

import Foundation
import Testing

import PocketNutritionCore

/// A saved meal item keeps its builder row's portion, so editing the meal reopens each row as it was
/// entered and a method change still converts the weight (website#133). The same cases, and the same
/// record JSON, are asserted on Android (`ItemPortionTest`).
@Suite("item portion")
struct ItemPortionTests {

    /// Two grilled fillets, weighed cooked: 2 x 120 g raw, 75 % yield when grilled.
    private let row = MealIngredient(
        id: "row-1", label: "poulet", ingredientId: "chicken_breast", cookingMethod: "grilled", quantity: 180,
        unit: "g", measuredState: "cooked", basePortionG: 120, portionFactor: 2,
        servingUnits: [
            ServingUnit(
                unit: "item", labels: [LocalizedText(lang: "fr", text: "filet"), LocalizedText(lang: "en", text: "fillet")],
                volumeMl: 0, grams: 120)
        ],
        selectedUnit: ServingUnit(
            unit: "item", labels: [LocalizedText(lang: "fr", text: "filet"), LocalizedText(lang: "en", text: "fillet")],
            volumeMl: 0, grams: 120),
        unitCount: 2, displayUnit: "g", canEatRaw: false, yieldFactors: ["grilled": 0.75, "boiled": 0.9],
        imageUrl: nil, servingMode: "item")

    /// The vault record both apps write for that row, and read back.
    private let recordJSON = """
        {"v":2,"id":"5f0c1d3e-1111-4a4a-9b9b-000000000001","saved_at":1764590400,"updated_at":1764590400,\
        "items":[{"id":"5f0c1d3e-2222-4a4a-9b9b-000000000002","ingredient_id":"chicken_breast","label":"poulet",\
        "quantity_g":180,"cooking_method":"grilled","measured_state":"cooked","portion":{"unit":"g",\
        "display_unit":"g","base_portion_g":120,"portion_factor":2,"unit_count":2,"selected_unit":"item",\
        "serving_units":[{"unit":"item","labels":[{"lang":"fr","text":"filet"},{"lang":"en","text":"fillet"}],\
        "volume_ml":0,"grams":120}],"serving_mode":"item","yield_factors":{"grilled":0.75,"boiled":0.9},\
        "can_eat_raw":false}},{"id":"5f0c1d3e-3333-4a4a-9b9b-000000000003","ingredient_id":"rice",\
        "label":"riz","quantity_g":150,"cooking_method":"boiled","measured_state":"cooked"}],\
        "totals":{"energy_kcal":500,"protein_g":40,"carbohydrates_g":50,"fat_g":10},"slot":"lunch"}
        """

    private func reopen(_ item: MealRecordPayload.Item) -> MealIngredient {
        savedItemRow(
            id: "row-1", label: item.label, ingredientId: item.ingredientId ?? "", cookingMethod: item.cookingMethod,
            quantity: item.quantityG, measuredState: item.measuredState, portion: item.portion)
    }

    @Test("a saved row reopens exactly as it was entered")
    func roundTrip() throws {
        let item = MealRecordPayload.Item(
            id: "i", ingredientId: row.ingredientId, label: row.label, quantityG: row.quantity,
            cookingMethod: row.cookingMethod, measuredState: row.measuredState, portion: ItemPortion(row: row))
        let payload = MealRecordPayload(
            id: "m", savedAt: 0, updatedAt: 0, items: [item],
            totals: .init(energyKcal: 0, proteinG: 0, carbohydratesG: 0, fatG: 0))
        let decoded = try decodeMealRecord(try encodeMealRecord(payload), expectedId: "m")
        #expect(reopen(decoded.items[0]) == row)
    }

    @Test("the record JSON both apps share reopens two fillets, and a method change converts the weight")
    func sharedRecord() throws {
        let record = try decodeMealRecord(Data(recordJSON.utf8), expectedId: "5f0c1d3e-1111-4a4a-9b9b-000000000001")
        let chicken = reopen(record.items[0])
        #expect(chicken == row)
        let boiled = applyMethodChange(chicken, to: "boiled")
        #expect(boiled.quantity == 216)  // 2 x 120 g raw x 0.9
        #expect(boiled.measuredState == "cooked")
    }

    @Test("an item saved before the portion existed reopens as one portion in grams, with nothing to convert")
    func oldItem() throws {
        let record = try decodeMealRecord(Data(recordJSON.utf8), expectedId: "5f0c1d3e-1111-4a4a-9b9b-000000000001")
        let rice = reopen(record.items[1])
        #expect(rice.quantity == 150 && rice.basePortionG == 150 && rice.portionFactor == 1)
        #expect(rice.unit == "g" && rice.servingUnits.isEmpty && rice.yieldFactors.isEmpty)
        #expect(applyMethodChange(rice, to: "steamed").quantity == 150)
    }

    @Test("a portion may leave out its empty serving units and yield factors")
    func sparsePortion() throws {
        let json = #"{"unit":"ml","display_unit":"ml","base_portion_g":200,"portion_factor":1,"unit_count":1}"#
        let portion = try JSONDecoder().decode(ItemPortion.self, from: Data(json.utf8))
        #expect(portion.servingUnits.isEmpty && portion.yieldFactors.isEmpty && portion.selectedUnit == nil)
        #expect(portion.unit == "ml")
    }

    @Test("the portion is written in snake_case and left out when absent")
    func encoding() throws {
        let item = MealRecordPayload.Item(
            id: "i", ingredientId: "x", label: "x", quantityG: 1, cookingMethod: "raw", measuredState: "raw")
        let payload = MealRecordPayload(
            id: "m", savedAt: 0, updatedAt: 0, items: [item],
            totals: .init(energyKcal: 0, proteinG: 0, carbohydratesG: 0, fatG: 0))
        let plain = String(decoding: try encodeMealRecord(payload), as: UTF8.self)
        #expect(!plain.contains("portion"))
        var withPortion = payload
        withPortion.items[0].portion = ItemPortion(row: row)
        let text = String(decoding: try encodeMealRecord(withPortion), as: UTF8.self)
        #expect(text.contains("\"base_portion_g\":120") && text.contains("\"volume_ml\":0"))
        #expect(text.contains("\"selected_unit\":\"item\"") && !text.contains("industrial"))
    }
}
