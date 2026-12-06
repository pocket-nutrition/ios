// SPDX-License-Identifier: MPL-2.0

import Foundation
import Testing

import PocketNutritionCore

/// One slot view (website#201): flattening a slot's meals into one list of foods, mapping an add (one record
/// per food, `pending` until computed), an edit and a delete of one food back to the meal records
/// (older multi-food meals and undo included), and which of yesterday's slots an empty slot offers to copy. Android's
/// `SlotFoodsTest` asserts the same cases.
@Suite("slot foods")
struct SlotFoodsTests {

    private static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    /// 2026-12-02 00:00 UTC, a Wednesday.
    private static let day = 1_796_169_600.0

    private func at(_ hour: Int, _ minute: Int = 0, dayOffset: Int = 0) -> Double {
        Self.day + Double(dayOffset * 86_400 + hour * 3_600 + minute * 60)
    }

    private func macros(_ kcal: Double, _ p: Double = 1, _ c: Double = 2, _ f: Double = 3) -> MealRecordPayload.Totals {
        .init(energyKcal: kcal, proteinG: p, carbohydratesG: c, fatG: f)
    }

    private func food(_ id: String, kcal: Double?) -> MealRecordPayload.Item {
        .init(
            id: id, ingredientId: "ing-\(id)", label: id, quantityG: 100, cookingMethod: "raw", measuredState: "raw",
            macros: kcal.map { macros($0) })
    }

    private func meal(
        _ id: String, at time: Double, slot: MealSlot?, _ items: [MealRecordPayload.Item],
        nutrients: NutrientTotals? = NutrientTotals(["energyKcal": 1, "fiberG": 2])
    ) -> MealRecordPayload {
        let totals = items.compactMap(\.macros).reduce(MealRecordPayload.Totals.zero, +)
        return MealRecordPayload(
            id: id, savedAt: time, updatedAt: time, items: items, totals: totals, slot: slot?.rawValue,
            nutrients: nutrients)
    }

    // MARK: - Flattening

    @Test("a slot lists every food of its meals, oldest meal first, each meal's foods in order")
    func flattening() {
        let meals = [
            meal("late", at: at(12, 40), slot: .lunch, [food("pomme", kcal: 77)]),
            meal("snack", at: at(16), slot: .snack, [food("yaourt", kcal: 98)]),
            meal("early", at: at(12), slot: .lunch, [food("saumon", kcal: 233), food("riz", kcal: 236)]),
            // Saved before slots: filed by its time, 13:00 is lunch.
            meal("legacy", at: at(13), slot: nil, [food("pain", kcal: 80)]),
            // Moved to lunch from its own header: the slot wins over the time.
            meal("moved", at: at(19), slot: .lunch, [food("fromage", kcal: 120)]),
        ]
        let lunch = slotFoods(meals, slot: .lunch, calendar: Self.calendar)
        #expect(lunch.map(\.item.id) == ["saumon", "riz", "pomme", "pain", "fromage"])
        #expect(lunch.map(\.mealId) == ["early", "early", "late", "legacy", "moved"])
        #expect(slotFoods(meals, slot: .dinner, calendar: Self.calendar).isEmpty)
    }

    @Test("two meals saved at the same second keep their saving order")
    func flatteningTie() {
        let meals = [
            meal("b", at: at(8), slot: .breakfast, [food("pain", kcal: 80)]),
            meal("a", at: at(8), slot: .breakfast, [food("café", kcal: 2)]),
        ]
        #expect(slotFoods(meals, slot: .breakfast, calendar: Self.calendar).map(\.item.id) == ["pain", "café"])
    }

    @Test("a pending food awaits its figures; a computed food and an older food without macros do not")
    func awaiting() {
        var pending = meal("p", at: at(12), slot: .lunch, [food("riz", kcal: nil)], nutrients: nil)
        pending.pending = true
        let older = meal("o", at: at(12, 30), slot: .lunch, [food("pain", kcal: nil), food("pomme", kcal: 77)])
        let lunch = slotFoods([pending, older], slot: .lunch, calendar: Self.calendar)
        #expect(lunch.map(\.isAwaitingFigures) == [true, false, false])
    }

    @Test("the P/G/L line shows only when a counted food of its own brings macros, never for a quick add alone")
    func macroLine() {
        let quick = MealRecordPayload.Item(
            id: "q", ingredientId: nil, label: "1234 kcal", quantityG: 0, cookingMethod: "", measuredState: "",
            energyKcal: 1234)
        var pending = meal("p", at: at(12, 10), slot: .lunch, [food("pain", kcal: nil)], nutrients: nil)
        pending.pending = true
        var gone = food("algue", kcal: nil)
        gone.available = false
        let quickMeal = meal("q", at: at(12), slot: .lunch, [quick])
        let goneMeal = meal("g", at: at(12, 20), slot: .lunch, [gone])
        func lunch(_ meals: [MealRecordPayload]) -> [SlotFood] { slotFoods(meals, slot: .lunch, calendar: Self.calendar) }
        // website#207: a quick add and a food still "en calcul…": no "P 0 g · G 0 g · L 0 g".
        #expect(!showsMacros(lunch([quickMeal, pending])))
        #expect(!showsMacros(lunch([pending])))
        #expect(!showsMacros(lunch([quickMeal])))
        #expect(!showsMacros(lunch([quickMeal, goneMeal])))
        #expect(!showsMacros([]))
        // Once the food is computed, or an older food counted from its meal's totals, the line is back.
        #expect(showsMacros(lunch([quickMeal, pending, meal("c", at: at(12, 30), slot: .lunch, [food("riz", kcal: 236)])])))
        #expect(showsMacros(lunch([meal("o", at: at(12, 30), slot: .lunch, [food("pain", kcal: nil)])])))
    }

    // MARK: - Add

    @Test("adding foods writes one pending record per food in the slot, in order; a quick add counts at once")
    func add() throws {
        let quick = MealRecordPayload.Item(
            id: "q", ingredientId: nil, label: "120 kcal", quantityG: 0, cookingMethod: "", measuredState: "",
            energyKcal: 120)
        var yaourt = food("yaourt", kcal: 98)
        yaourt.available = false
        var next = 0
        let patch = addingFoods([yaourt, quick, food("pomme", kcal: nil)], to: .snack, savedAt: at(16), now: at(16, 1)) {
            next += 1
            return "r\(next)"
        }
        #expect(patch.deletes.isEmpty && patch.isExact)
        #expect(patch.upserts.map(\.id) == ["r1", "r2", "r3"])
        #expect(patch.upserts.map(\.savedAt) == [at(16), at(16) + 1, at(16) + 2])
        #expect(patch.upserts.allSatisfy { $0.slot == "snack" && $0.updatedAt == at(16, 1) && $0.items.count == 1 })
        #expect(patch.upserts.map { $0.items[0].id } == ["yaourt", "q", "pomme"])
        #expect(patch.toCompute == ["r1", "r3"])
        let first = patch.upserts[0]
        #expect(first.items[0].macros == nil && first.items[0].available == nil)
        #expect(first.totals == .zero && first.nutrients == nil)
        let typed = patch.upserts[1]
        #expect(typed.pending == nil && typed.items == [quick])
        #expect(typed.totals == .init(energyKcal: 120, proteinG: 0, carbohydratesG: 0, fatG: 0))
        #expect(typed.nutrients == NutrientTotals(["energyKcal": 120]))
    }

    @Test("foods added from a past day's slot are dated on that day, in that slot")
    func addToPastDay() {
        let monday = Date(timeIntervalSince1970: Self.day - 2 * 86_400)
        let now = Date(timeIntervalSince1970: at(12, 30))
        let savedAt = slotTime(for: .breakfast, on: monday, now: now, calendar: Self.calendar).timeIntervalSince1970
        let patch = addingFoods([food("pain", kcal: nil)], to: .breakfast, savedAt: savedAt, now: at(12, 30)) { "r" }
        let record = patch.upserts[0]
        #expect(Self.calendar.isDate(Date(timeIntervalSince1970: record.savedAt), inSameDayAs: monday))
        #expect(recordSlot(record, calendar: Self.calendar) == .breakfast)
        #expect(slotFoods(patch.upserts, slot: .breakfast, calendar: Self.calendar).map(\.item.id) == ["pain"])
    }

    @Test("undoing an add deletes the records it created")
    func addAndUndo() {
        let patch = addingFoods([food("a", kcal: nil), food("b", kcal: nil)], to: .lunch, savedAt: at(12), now: at(12)) {
            UUID().uuidString
        }
        let undo = undoing(patch, originals: [], now: at(12, 1))
        #expect(undo.upserts.isEmpty)
        #expect(undo.deletes == patch.upserts.map(\.id))
    }

    // MARK: - Edit

    @Test("editing the food of a one-food record rewrites that record, pending, the food without figures")
    func editOwnRecord() throws {
        let original = meal("m", at: at(12), slot: .lunch, [food("riz", kcal: 236)])
        var riz = original.items[0]
        riz.quantityG = 200
        let patch = try #require(editingFood(riz, in: original, now: at(14), newMealId: "new", calendar: Self.calendar))
        #expect(patch.deletes.isEmpty && patch.isExact)
        #expect(patch.toCompute == ["m"])
        let edited = try #require(patch.upserts.first)
        #expect(patch.upserts.count == 1)
        #expect(edited.id == "m" && edited.savedAt == original.savedAt && edited.updatedAt == at(14))
        #expect(edited.items.map(\.quantityG) == [200] && edited.items[0].macros == nil)
        #expect(edited.totals == .zero && edited.nutrients == nil)
        #expect(editingFood(food("absent", kcal: 1), in: original, now: at(14), newMealId: "n") == nil)
    }

    @Test("editing a food of an older meal splits it into its own pending record; the meal goes on without it")
    func editSplitsOlderMeal() throws {
        let original = meal("m", at: at(12), slot: .lunch, [food("saumon", kcal: 233), food("riz", kcal: 236)])
        var riz = original.items[1]
        riz.quantityG = 200
        let patch = try #require(editingFood(riz, in: original, now: at(14), newMealId: "new", calendar: Self.calendar))
        #expect(patch.isExact && patch.deletes.isEmpty)
        #expect(patch.upserts.map(\.id) == ["m", "new"])
        #expect(patch.toCompute == ["m", "new"])
        #expect(patch.upserts[0].items.map(\.id) == ["saumon"] && patch.upserts[0].totals == macros(233))
        let split = patch.upserts[1]
        #expect(split.slot == "lunch" && split.savedAt == original.savedAt && split.updatedAt == at(14))
        #expect(split.items.map(\.id) == ["riz"] && split.items[0].quantityG == 200 && split.items[0].macros == nil)
        #expect(split.totals == .zero && split.nutrients == nil)
        let lunch = slotFoods(patch.upserts, slot: .lunch, calendar: Self.calendar)
        #expect(lunch.map(\.item.id) == ["saumon", "riz"])
        #expect(lunch.map(\.isAwaitingFigures) == [false, true])
    }

    @Test("editing a food of a meal without per-food figures needs the server first; a quick add is not edited")
    func editOlderMealWithoutFigures() throws {
        var older = meal("m", at: at(12), slot: .lunch, [food("a", kcal: nil), food("b", kcal: nil)])
        older.totals = macros(300, 10, 20, 30)
        let patch = try #require(editingFood(older.items[0], in: older, now: at(14), newMealId: "n", calendar: Self.calendar))
        #expect(!patch.isExact)
        let quick = MealRecordPayload.Item(
            id: "q", ingredientId: nil, label: "350 kcal", quantityG: 0, cookingMethod: "", measuredState: "",
            energyKcal: 350)
        let typed = meal("t", at: at(12), slot: .lunch, [quick])
        #expect(editingFood(quick, in: typed, now: at(14), newMealId: "n") == nil)
    }

    @Test("the server's answer fills the food's figures and clears the pending mark")
    func edit() throws {
        let original = meal("m", at: at(12), slot: .lunch, [food("saumon", kcal: 233), food("riz", kcal: 236)])
        var edited = original
        edited.items[1].quantityG = 200
        edited.pending = true

        let answers = [
            FoodAnswer(isAvailable: true, macros: macros(233, 26, 0, 14), nutrients: NutrientTotals(["energyKcal": 233])),
            FoodAnswer(isAvailable: true, macros: macros(314, 6, 70, 1), nutrients: NutrientTotals(["energyKcal": 314, "fiberG": 1])),
        ]
        let answered = try #require(answering(edited, with: answers, updatedAt: at(14)))
        #expect(answered.items.map(\.macros) == [macros(233, 26, 0, 14), macros(314, 6, 70, 1)])
        #expect(answered.totals == macros(547, 32, 70, 15))
        #expect(answered.nutrients == NutrientTotals(["energyKcal": 547, "fiberG": 1]))
        #expect(answered.updatedAt == at(14))
        #expect(answered.id == original.id && answered.savedAt == original.savedAt)
        #expect(answered.pending == nil)
    }

    @Test("a quick add is not asked about and counts its typed energy; an unavailable answer counts nothing")
    func editWithQuickAddAndUnavailable() throws {
        let quick = MealRecordPayload.Item(
            id: "q", ingredientId: nil, label: "350 kcal", quantityG: 0, cookingMethod: "", measuredState: "",
            energyKcal: 350)
        let m = meal("m", at: at(12), slot: .lunch, [food("a", kcal: 100), quick, food("b", kcal: 50)])
        #expect(requestedFoods(m).map(\.id) == ["a", "b"])
        let answers = [
            FoodAnswer(isAvailable: false, macros: .zero, nutrients: .empty),
            FoodAnswer(isAvailable: true, macros: macros(60), nutrients: NutrientTotals(["energyKcal": 60])),
        ]
        let answered = try #require(answering(m, with: answers, updatedAt: at(13)))
        #expect(answered.items[0].available == false && answered.items[0].macros == nil)
        #expect(answered.items[1] == quick)
        #expect(answered.items[2].macros == macros(60))
        #expect(answered.totals == macros(410, 1, 2, 3))
        #expect(answered.nutrients == NutrientTotals(["energyKcal": 410]))
        #expect(answering(m, with: [answers[0]], updatedAt: at(13)) == nil)
    }

    // MARK: - Delete

    @Test("deleting a food rewrites its meal from the other foods' figures, pending its nutrients")
    func deleteOne() throws {
        let m = meal("m", at: at(12), slot: .lunch, [food("saumon", kcal: 233), food("haricots", kcal: 37), food("riz", kcal: 236)])
        let patch = try #require(removingFood("haricots", from: m, now: at(14)))
        #expect(patch.deletes.isEmpty)
        #expect(patch.isExact)
        #expect(patch.toCompute == ["m"])
        let kept = try #require(patch.upserts.first)
        #expect(kept.id == "m" && kept.savedAt == m.savedAt && kept.updatedAt == at(14))
        #expect(kept.items.map(\.id) == ["saumon", "riz"])
        #expect(kept.totals == macros(469, 2, 4, 6))
        #expect(kept.nutrients == nil)
        #expect(removingFood("absent", from: m, now: at(14)) == nil)
    }

    @Test("deleting a meal's last food deletes the meal, and undo puts it back exactly")
    func deleteLastAndUndo() throws {
        let m = meal("m", at: at(12), slot: .lunch, [food("pomme", kcal: 77)])
        let patch = try #require(removingFood("pomme", from: m, now: at(14)))
        #expect(patch.upserts.isEmpty && patch.deletes == ["m"] && patch.toCompute.isEmpty)

        let undo = undoing(patch, originals: [m], now: at(14, 1))
        #expect(undo.deletes.isEmpty)
        var expected = m
        expected.updatedAt = at(14, 1)
        #expect(undo.upserts == [expected])
    }

    @Test("undoing a delete inside a meal restores its foods, totals and nutrients")
    func deleteOneAndUndo() throws {
        let m = meal("m", at: at(12), slot: .lunch, [food("saumon", kcal: 233), food("haricots", kcal: 37)])
        let patch = try #require(removingFood("haricots", from: m, now: at(14)))
        let undo = undoing(patch, originals: [m], now: at(14, 1))
        let restored = try #require(undo.upserts.first)
        #expect(undo.deletes.isEmpty)
        #expect(restored.items == m.items && restored.totals == m.totals && restored.nutrients == m.nutrients)
        #expect(restored.updatedAt == at(14, 1) && restored.pending == nil)
    }

    @Test("a meal saved before per-food macros: the deleted food's share comes off when known, else the server decides")
    func deleteFromOlderMeal() throws {
        var older = meal("m", at: at(12), slot: .lunch, [food("a", kcal: nil), food("b", kcal: 40), food("c", kcal: nil)])
        older.totals = macros(300, 10, 20, 30)
        let knownShare = try #require(removingFood("b", from: older, now: at(14)))
        #expect(knownShare.isExact)
        #expect(knownShare.upserts.first?.totals == macros(260, 9, 18, 27))

        let unknownShare = try #require(removingFood("a", from: older, now: at(14)))
        #expect(!unknownShare.isExact)
        #expect(unknownShare.toCompute == ["m"])
    }

    // MARK: - Holding

    @Test("a food is found in its meal by its own id")
    func holding() {
        let meals = [
            meal("a", at: at(8), slot: .breakfast, [food("pain", kcal: 80)]),
            meal("b", at: at(12), slot: .lunch, [food("riz", kcal: 236)]),
        ]
        #expect(mealHolding("riz", in: meals)?.id == "b")
        #expect(mealHolding("absent", in: meals) == nil)
    }

    // MARK: - The same as yesterday

    @Test("Déjeuner and Dîner offer yesterday's lunch then yesterday's dinner; Petit-déjeuner and En-cas their own slot")
    func sameAsYesterdayRule() {
        #expect(sameAsYesterdaySources(for: .breakfast) == [.breakfast])
        #expect(sameAsYesterdaySources(for: .lunch) == [.lunch, .dinner])
        #expect(sameAsYesterdaySources(for: .dinner) == [.lunch, .dinner])
        #expect(sameAsYesterdaySources(for: .snack) == [.snack])
    }

    @Test("an empty Dîner offers yesterday's lunch and dinner as two named lines, each with its meals in order")
    func sameAsYesterdayTwoLines() {
        let yesterday = [
            meal("y2", at: at(20, dayOffset: -1), slot: .dinner, [food("pâtes", kcal: 232)]),
            meal("y1", at: at(19, 30, dayOffset: -1), slot: .dinner, [food("poulet", kcal: 331), food("courgette", kcal: 24)]),
            meal("yl", at: at(12, dayOffset: -1), slot: .lunch, [food("riz", kcal: 236)]),
            meal("yb", at: at(8, dayOffset: -1), slot: .breakfast, [food("pain", kcal: 80)]),
        ]
        let today = [meal("t", at: at(12), slot: .lunch, [food("saumon", kcal: 233)])]
        let offers = sameAsYesterday(today: today, yesterday: yesterday, slot: .dinner, calendar: Self.calendar)
        #expect(offers.map(\.source) == [.lunch, .dinner])
        #expect(offers.map(\.namesSource) == [true, true])
        let mealIds = offers.map { $0.meals.map(\.id) }
        #expect(mealIds == [["yl"], ["y1", "y2"]])
    }

    @Test("an empty Déjeuner shows only the line whose source held foods, still named")
    func sameAsYesterdayOneOfTwo() {
        let yesterday = [meal("yd", at: at(20, dayOffset: -1), slot: .dinner, [food("pâtes", kcal: 232)])]
        let offers = sameAsYesterday(today: [], yesterday: yesterday, slot: .lunch, calendar: Self.calendar)
        #expect(offers == [YesterdayOffer(source: .dinner, namesSource: true, meals: yesterday)])
    }

    @Test("Petit-déjeuner and En-cas offer yesterday's same slot, one unnamed line")
    func sameAsYesterdaySameSlot() {
        let yesterday = [
            meal("yb", at: at(8, dayOffset: -1), slot: .breakfast, [food("pain", kcal: 80)]),
            meal("yd", at: at(20, dayOffset: -1), slot: .dinner, [food("pâtes", kcal: 232)]),
        ]
        let offers = sameAsYesterday(today: [], yesterday: yesterday, slot: .breakfast, calendar: Self.calendar)
        #expect(offers == [YesterdayOffer(source: .breakfast, namesSource: false, meals: [yesterday[0]])])
        #expect(sameAsYesterday(today: [], yesterday: yesterday, slot: .snack, calendar: Self.calendar).isEmpty)
    }

    @Test("not offered once the slot holds something today, nor when no source slot held foods yesterday")
    func sameAsYesterdayNotOffered() {
        let yesterday = [meal("yl", at: at(12, dayOffset: -1), slot: .lunch, [food("riz", kcal: 236)])]
        let today = [meal("t", at: at(12, 30), slot: .lunch, [food("saumon", kcal: 233)])]
        #expect(sameAsYesterday(today: today, yesterday: yesterday, slot: .lunch, calendar: Self.calendar).isEmpty)
        #expect(sameAsYesterday(today: today, yesterday: yesterday, slot: .breakfast, calendar: Self.calendar).isEmpty)
        #expect(sameAsYesterday(today: [], yesterday: [], slot: .dinner, calendar: Self.calendar).isEmpty)
        let emptyMeals = [
            meal("e", at: at(12, dayOffset: -1), slot: .lunch, []),
            meal("f", at: at(20, dayOffset: -1), slot: .dinner, []),
        ]
        #expect(sameAsYesterday(today: [], yesterday: emptyMeals, slot: .dinner, calendar: Self.calendar).isEmpty)
    }

    @Test("the copy has new ids, the same foods and figures, today's slot and keeps its order")
    func copy() {
        let yesterday = [
            meal("y1", at: at(19, 30, dayOffset: -1), slot: .dinner, [food("poulet", kcal: 331), food("courgette", kcal: 24)]),
            meal("y2", at: at(20, dayOffset: -1), slot: nil, [food("pâtes", kcal: 232)]),
        ]
        var next = 0
        let copies = copyingMeals(yesterday, to: .dinner, savedAt: at(19, 30), now: at(9)) {
            next += 1
            return "new-\(next)"
        }
        #expect(copies.map(\.id) == ["new-1", "new-4"])
        #expect(copies[0].items.map(\.id) == ["new-2", "new-3"])
        #expect(copies.map(\.savedAt) == [at(19, 30), at(19, 30) + 1])
        #expect(copies.allSatisfy { $0.slot == "dinner" && $0.updatedAt == at(9) })
        for (copy, original) in zip(copies, yesterday) {
            #expect(copy.items.map(\.label) == original.items.map(\.label))
            #expect(copy.items.map(\.macros) == original.items.map(\.macros))
            #expect(copy.totals == original.totals && copy.nutrients == original.nutrients)
        }
        #expect(copies.flatMap(\.items).count == 3)
    }

    @Test("a food put into a slot is dated now in the slot of the moment, else at the slot's usual time")
    func time() {
        let today = Date(timeIntervalSince1970: Self.day)
        let now = Date(timeIntervalSince1970: at(12, 30))
        #expect(slotTime(for: .lunch, on: today, now: now, calendar: Self.calendar) == now)
        #expect(slotTime(for: .dinner, on: today, now: now, calendar: Self.calendar).timeIntervalSince1970 == at(19, 30))
        let yesterday = Date(timeIntervalSince1970: Self.day - 86_400)
        #expect(slotTime(for: .lunch, on: yesterday, now: now, calendar: Self.calendar).timeIntervalSince1970 == at(12, 30, dayOffset: -1))
    }

    @Test("the journal counts one meal per day and slot, whatever the number of food records (website#226)")
    func mealCount() {
        #expect(journalMealCount([], calendar: Self.calendar) == 0)
        // The store screenshots' day: 4 foods at breakfast, 3 at lunch, 2 as a snack, each its own record.
        let day = ["pain", "beurre", "confiture", "yaourt"].map { meal($0, at: at(8), slot: .breakfast, [food($0, kcal: 50)]) }
            + ["riz", "poulet", "brocoli"].map { meal($0, at: at(12, 30), slot: .lunch, [food($0, kcal: 50)]) }
            + ["pomme", "yaourt-2"].map { meal($0, at: at(16), slot: .snack, [food($0, kcal: 50)]) }
        #expect(journalMealCount(day, calendar: Self.calendar) == 3)
        // An older record holding several foods is one meal; the same slot on another day is another meal.
        let older = meal("older", at: at(12, dayOffset: -1), slot: .lunch, [food("saumon", kcal: 233), food("riz", kcal: 236)])
        #expect(journalMealCount(day + [older], calendar: Self.calendar) == 4)
        // A record saved before slots is filed by its time: 13:00 is lunch, the same meal as today's lunch.
        let legacy = meal("legacy", at: at(13), slot: nil, [food("pain", kcal: 80)])
        #expect(journalMealCount(day + [legacy], calendar: Self.calendar) == 3)
    }
}
