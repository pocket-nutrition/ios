// SPDX-License-Identifier: MPL-2.0

import Foundation
import Testing

import PocketNutritionCore

/// Mes plats (meal-logging step 6): the dish store's file, the unit of each food, the cached kcal per
/// portion, the list order, dish mode and adding a dish to a meal. Android's `DishesTest` runs the same
/// cases.
@Suite("dishes")
struct DishesTests {

    private static let paris: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Paris")!
        return calendar
    }()

    private static func at(_ hour: Int, _ minute: Int = 0, day: Int = 3) -> Date {
        paris.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    private static let milk = DishItem(
        ingredientId: "lait_demi_ecreme", label: "Lait demi-écrémé", quantity: 200, unit: "ml",
        cookingMethod: "raw", measuredState: "raw")
    private static let oats = DishItem(
        ingredientId: "flocons_avoine", label: "Flocons d’avoine", quantity: 60, unit: "g",
        cookingMethod: "raw", measuredState: "raw")

    private static func decoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }

    private static func encoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }

    // MARK: - Unit

    @Test("a millilitre food keeps its unit through the file and back into a row, with no portion")
    func millilitresRoundTrip() throws {
        let dish = Dish.new(name: "Porridge", servings: 1, items: [Self.milk, Self.oats], now: Self.at(8))
        let data = try Self.encoder().encode(dish)
        let json = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        let items = try #require(json["items"] as? [[String: Any]])
        #expect(items.map { $0["unit"] as? String } == ["ml", "g"])
        #expect(items.first?["quantityG"] as? Double == 200)

        let read = try Self.decoder().decode(Dish.self, from: data)
        #expect(read == dish)
        let row = read.items[0].row(id: "r1")
        #expect(row.unit == "ml")
        #expect(row.displayUnit == "ml")
        #expect(row.quantity == 200)
        #expect(row.ingredientId == "lait_demi_ecreme")
    }

    @Test("dishes of a version 2 file read their unit from the portion, else grams")
    func olderDishesMigrate() throws {
        let v2 = #"""
        {"id":"6F1C9A52-3D5B-4E10-9A7E-2B8D4C1E0F11","name":"Bol du matin","servings":2,
         "createdAt":"2026-11-02T07:30:00Z","updatedAt":"2026-11-02T07:30:00Z",
         "items":[
          {"id":"0E5B7C21-1111-4A3B-8C9D-000000000001","ingredientId":"lait_demi_ecreme","label":"Lait",
           "quantityG":250,"cookingMethod":"raw","measuredState":"raw",
           "portion":{"unit":"ml","display_unit":"ml","base_portion_g":250,"portion_factor":1,"unit_count":1}},
          {"id":"0E5B7C21-1111-4A3B-8C9D-000000000002","ingredientId":"flocons_avoine","label":"Avoine",
           "quantityG":60,"cookingMethod":"raw","measuredState":"raw","macros":{"energyKcal":1,"proteinG":1,"carbohydratesG":1,"fatG":1}},
          {"id":"0E5B7C21-1111-4A3B-8C9D-000000000003","label":"Miel","quantityG":10,"cookingMethod":"raw",
           "measuredState":"raw","portion":{"unit":"G","display_unit":"g","base_portion_g":10,"portion_factor":1,"unit_count":1}}
         ]}
        """#
        let dish = try Self.decoder().decode(Dish.self, from: Data(v2.utf8))
        #expect(dish.items.map(\.unit) == ["ml", "g", "g"])
        #expect(dish.items.map(\.quantity) == [250, 60, 10])
        #expect(dish.items[2].ingredientId == nil)
        #expect(dish.useCount == 0)
        #expect(dish.lastUsedAt == nil)
        #expect(dish.kcalPerPortion == nil)
        #expect(dishItemUnit(stored: nil, portionUnit: nil) == "g")
        #expect(dishItemUnit(stored: "ML", portionUnit: "g") == "ml")

        // Written again, every food carries its unit, so the next read needs no portion.
        let rewritten = try JSONSerialization.jsonObject(with: Self.encoder().encode(dish)) as? [String: Any]
        let items = try #require(rewritten?["items"] as? [[String: Any]])
        #expect(items.map { $0["unit"] as? String } == ["ml", "g", "g"])
        #expect(items[1]["macros"] == nil)
    }

    // MARK: - Cached kcal per portion

    @Test("the kcal per portion come from the API's answer, and follow the dish when it changes")
    func cachedKcal() {
        let now = Self.at(8)
        let dish = Dish.new(name: "Porridge", servings: 2, items: [Self.milk, Self.oats], now: now, kcalTotal: Self.exact(520))
        #expect(dish.kcalPerPortion == 260)

        // Two portions become four: a quarter of the same total, no request needed.
        let four = dish.withServings(4, now: now)
        #expect(four.kcalPerPortion == 130)
        #expect(four.withServings(0, now: now).servings == 1)

        // Same foods: the cache stays. Other foods: unknown ("—") until the API answers again.
        #expect(dish.withItems([Self.milk, Self.oats], now: now).kcalPerPortion == 260)
        var lessMilk = Self.milk
        lessMilk.quantity = 150
        let edited = dish.withItems([lessMilk, Self.oats], now: now)
        #expect(edited.kcalPerPortion == nil)
        #expect(dish.withItems([lessMilk, Self.oats], now: now, kcalTotal: Self.exact(450)).kcalPerPortion == 225)

        // An answer for the foods as they were is dropped; one for the foods as they are is kept.
        #expect(edited.withKcal(total: Self.exact(520), answeredItems: dish.items, answeredServings: 2).kcalPerPortion == nil)
        #expect(edited.withKcal(total: Self.exact(450), answeredItems: edited.items, answeredServings: 2).kcalPerPortion == 225)
        #expect(edited.withKcal(total: Self.exact(450), answeredItems: edited.items, answeredServings: 3).kcalPerPortion == nil)
    }

    @Test("a dish's total counts the foods the API could compute, and is unknown when it could compute none")
    func kcalTotal() {
        #expect(dishKcalTotal(itemKcal: [121, 98]) == Self.exact(219))
        #expect(dishKcalTotal(itemKcal: [121, nil, 98]) == NutrientSum(total: 219, minimum: true))
        #expect(dishKcalTotal(itemKcal: [nil, nil]) == nil)
        #expect(dishKcalTotal(itemKcal: []) == nil)
    }

    @Test("a dish with a food of unknown energy keeps its kcal as a minimum, through every change and the file")
    func minimumKcal() throws {
        let now = Self.at(8)
        let least = NutrientSum(total: 400, minimum: true)
        let dish = Dish.new(name: "Quark", servings: 2, items: [Self.milk, Self.oats], now: now, kcalTotal: least)
        #expect(dish.portionKcal == NutrientSum(total: 200, minimum: true))
        #expect(dish.withServings(4, now: now).portionKcal == NutrientSum(total: 100, minimum: true))
        #expect(dish.duplicated(name: "Copie", now: now).portionKcal == dish.portionKcal)
        #expect(try Self.decoder().decode(Dish.self, from: Self.encoder().encode(dish)).portionKcal == dish.portionKcal)
        // Its food answered since: exact again. Other foods: unknown.
        #expect(dish.withKcal(total: Self.exact(500), answeredItems: dish.items, answeredServings: 2).portionKcal == Self.exact(250))
        #expect(dish.withItems([Self.milk], now: now).portionKcal == NutrientSum(total: nil, minimum: false))
    }

    private static func exact(_ kcal: Double) -> NutrientSum { NutrientSum(total: kcal, minimum: false) }

    // MARK: - Order

    @Test("starred dishes come first, then the most used, then the most recent, then by name")
    func listOrder() {
        func dish(_ name: String, uses: Int, lastUsed: Int?) -> Dish {
            Dish(
                name: name, servings: 1, items: [Self.oats], createdAt: Self.at(7, day: 1),
                updatedAt: Self.at(7, day: 1), lastUsedAt: lastUsed.map { Self.at(12, day: $0) }, useCount: uses)
        }
        let soupe = dish("Soupe du soir", uses: 9, lastUsed: 2)
        let salade = dish("Salade niçoise", uses: 2, lastUsed: 3)
        let porridge = dish("Porridge du matin", uses: 5, lastUsed: 1)
        let poulet = dish("Poulet, riz, brocoli", uses: 2, lastUsed: 2)
        let chili = dish("Chili sin carne", uses: 0, lastUsed: nil)
        let blanquette = dish("Blanquette", uses: 0, lastUsed: nil)
        let starred: Set<UUID> = [salade.id, porridge.id]
        let ordered = dishesInListOrder([soupe, chili, salade, poulet, porridge, blanquette]) { starred.contains($0.id) }
        #expect(ordered.map(\.name) == [
            "Porridge du matin", "Salade niçoise", "Soupe du soir", "Poulet, riz, brocoli", "Blanquette",
            "Chili sin carne",
        ])
    }

    // MARK: - Dish mode

    @Test("dish mode saves a dish: a new one asks for its name, an existing one takes the new foods")
    func dishModeSave() {
        #expect(!AddScreenMode.meal.isDish)
        #expect(AddScreenMode.meal.showsCaptureTiles)
        #expect(AddScreenMode.dish(nil).isDish)
        #expect(AddScreenMode.dish(nil).asksForName)
        #expect(!AddScreenMode.dish(nil).showsCaptureTiles)
        let id = UUID()
        #expect(AddScreenMode.dish(id).isDish)
        #expect(!AddScreenMode.dish(id).asksForName)

        let rows = [Self.milk.row(id: "a"), Self.oats.row(id: "b")]
        let items = rows.map {
            DishItem(
                ingredientId: $0.ingredientId, label: $0.label, quantity: $0.quantity, unit: $0.unit,
                cookingMethod: $0.cookingMethod, measuredState: $0.measuredState, portion: ItemPortion(row: $0))
        }
        let dish = Dish.new(name: "  Porridge du matin ", servings: 0, items: items, now: Self.at(8), kcalTotal: Self.exact(382))
        #expect(dish.name == "Porridge du matin")
        #expect(dish.servings == 1)
        #expect(dish.kcalPerPortion == 382)
        #expect(dish.items.map(\.unit) == ["ml", "g"])
        #expect(dish.useCount == 0)
        #expect(Dish.new(name: "Sans réponse", servings: 2, items: items, now: Self.at(8)).kcalPerPortion == nil)

        #expect(dish.renamed("   ", now: Self.at(9)) == nil)
        #expect(dish.renamed(" Bol ", now: Self.at(9))?.name == "Bol")
        let copy = dish.duplicated(name: "Porridge du matin (copie)", now: Self.at(9))
        #expect(copy.id != dish.id)
        #expect(Set(copy.items.map(\.id)).isDisjoint(with: dish.items.map(\.id)))
        #expect(copy.items.map(\.quantity) == dish.items.map(\.quantity))
        #expect(copy.useCount == 0)
    }

    // MARK: - Add to a meal

    @Test("adding a dish to a meal adds one portion, now in the current slot, else at the slot's usual time")
    func addToMeal() {
        let now = Self.at(19, 30)
        #expect(dishMealDate(slot: .dinner, now: now, calendar: Self.paris) == now)
        #expect(dishMealDate(slot: .breakfast, now: now, calendar: Self.paris) == Self.at(8))
        #expect(dishMealDate(slot: .snack, now: now, calendar: Self.paris) == Self.at(16))

        let gratin = Dish.new(name: "Gratin", servings: 4, items: [Self.milk, Self.oats], now: now)
        let portion = gratin.portion()
        #expect(portion.map(\.quantity) == [50, 15])
        #expect(portion.map(\.unit) == ["ml", "g"])
        #expect(gratin.portion(parts: 2).map(\.quantity) == [100, 30])

        let used = gratin.markedUsed(now: now)
        #expect(used.useCount == 1)
        #expect(used.lastUsedAt == now)

        // The row a portion adds restarts its ladder from the portion's weight.
        let row = portion[0].row(id: "m").resized(to: portion[0].quantity)
        #expect(row.quantity == 50)
        #expect(row.basePortionG == 50)
        #expect(row.portionFactor == 1)
        #expect(row.unit == "ml")
    }

    @Test("a cooked food of a dish keeps its quantity on a portion button and on a method change")
    func cookedFoodKeepsItsQuantity() {
        let rice = DishItem(
            ingredientId: "rice_white", label: "riz blanc", quantity: 225, unit: "g", cookingMethod: "boiled",
            measuredState: "cooked",
            portion: ItemPortion(
                unit: "g", displayUnit: "g", basePortionG: 225 / 2.7, portionFactor: 1, unitCount: 1,
                selectedUnit: nil, servingUnits: [], servingMode: "weight",
                yieldFactors: ["boiled": 2.7, "steamed": 2.7, "fried": 2.5713], canEatRaw: false,
                industrial: nil, imageUrl: nil))
        let row = rice.row(id: "r").resized(to: 225)
        #expect(row.quantity == 225)
        #expect(row.measuredState == "cooked")
        #expect(selectPortion(row, factor: 1).quantity == 225) // was 608
        #expect(applyMethodChange(row, to: "fried").quantity == 214) // was 579
        #expect(applyMethodChange(row, to: "raw").quantity == 83)

        // Half the dish, then the same two changes.
        let half = row.resized(to: 112.5)
        #expect(selectPortion(half, factor: 1).quantity == 113)
        #expect(applyMethodChange(half, to: "fried").quantity == 107)

        // Weighed raw, or with no yield, the weight is its own base.
        var raw = row
        raw.measuredState = "raw"
        #expect(raw.resized(to: 80).basePortionG == 80)
        var noYield = row
        noYield.yieldFactors = [:]
        #expect(noYield.resized(to: 80).basePortionG == 80)
    }
}
