// SPDX-License-Identifier: MPL-2.0

import Testing

import PocketNutritionCore

/// The summary at the top of a meal's page (proposal E). Android's `MealSummaryTest` runs the same cases.
@Suite("meal summary")
struct MealSummaryTests {

    @Test("the meal's part ends where the day's ends")
    func mealInDay() {
        let bar = mealInDayBar(day: 51, meal: 37, reference: 75)
        #expect(bar?.rest == 51.0 / 75)
        #expect(bar?.partEnd == 51.0 / 75)
        #expect(abs((bar?.partStart ?? -1) - 14.0 / 75) < 1e-12)
    }

    @Test("past the target the day fills the bar and the meal keeps its length at the end")
    func pastTarget() {
        let bar = mealInDayBar(day: 100, meal: 30, reference: 75)
        #expect(bar?.rest == 1)
        #expect(bar?.partEnd == 1)
        #expect(abs((bar?.partStart ?? -1) - (1 - 30.0 / 75)) < 1e-12)
    }

    @Test("an empty meal draws no part")
    func emptyMeal() {
        let bar = mealInDayBar(day: 51, meal: 0, reference: 75)
        #expect(bar?.partStart == bar?.partEnd)
    }

    @Test("no bar without a usable reference")
    func noReference() {
        #expect(mealInDayBar(day: 10, meal: 5, reference: nil) == nil)
        #expect(mealInDayBar(day: 10, meal: 5, reference: 0) == nil)
        #expect(foodBar(food: 10, reference: nil) == nil)
    }

    @Test("a food alone is its part only, capped at the target")
    func food() {
        #expect(foodBar(food: 52, reference: 260) == SummaryBar(rest: 0, partStart: 0, partEnd: 0.2))
        #expect(foodBar(food: 400, reference: 260)?.partEnd == 1)
    }

    @Test("the reference is the target's min, else its max")
    func reference() {
        #expect(summaryReference(min: 75, max: 90) == 75)
        #expect(summaryReference(min: nil, max: 5) == 5)
        #expect(summaryReference(min: nil, max: nil) == nil)
    }

    @Test("live figures scale with the weight, for the same cooking only")
    func live() {
        let saved = MealNutrients(["energyKcal": 236, "proteinG": 5])
        let live = liveFoodNutrients(saved, savedQuantity: 150, quantity: 200, sameCookingAndState: true)
        #expect(abs((live?.nutrients["energyKcal"] ?? 0) - 236.0 * 200 / 150) < 1e-9)
        #expect(liveFoodNutrients(saved, savedQuantity: 150, quantity: 200, sameCookingAndState: false) == nil)
        #expect(liveFoodNutrients(saved, savedQuantity: 0, quantity: 200, sameCookingAndState: true) == nil)
        #expect(liveFoodNutrients(saved, savedQuantity: 150, quantity: 150, sameCookingAndState: true) == saved)
    }

    @Test("the fresh rows are the foods that were not there before, in the slot's order")
    func fresh() {
        #expect(freshFoodIds(before: ["a", "b"], after: ["a", "c", "b", "d"]) == ["c", "d"])
        #expect(freshFoodIds(before: ["a"], after: ["a"]).isEmpty)
    }
}
