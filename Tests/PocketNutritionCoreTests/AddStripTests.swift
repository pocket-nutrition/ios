// SPDX-License-Identifier: MPL-2.0

import Testing

import PocketNutritionCore

/// The add screen's strip of the last add (variant D+1) and the food a ticked row opens.
/// Android's `AddStripTest` runs the same cases.
@Suite("add strip")
struct AddStripTests {

    @Test("an add shows the strip, and the next add replaces it")
    func addReplaces() {
        var strip = AddStrip()
        #expect(!strip.isShown)
        strip.added(["pizza"])
        #expect(strip.isShown)
        #expect(strip.food == "pizza")
        strip.added(["rice", "beans"])
        #expect(strip.foodIds == ["rice", "beans"])
        #expect(strip.food == nil)
    }

    @Test("an add of no food changes nothing")
    func emptyAdd() {
        var strip = AddStrip(foodIds: ["pizza"])
        strip.added([])
        #expect(strip.foodIds == ["pizza"])
    }

    @Test("a new search folds the strip; the same text or a cleared field does not")
    func newSearch() {
        var strip = AddStrip(foodIds: ["pizza"])
        strip.searched(from: "pizza", to: "pizza ")
        #expect(strip.isShown)
        strip.searched(from: "350", to: "")
        #expect(strip.isShown)
        strip.searched(from: "pizza", to: "riz")
        #expect(!strip.isShown)
    }

    @Test("Annuler and Terminé fold the strip")
    func dismiss() {
        var strip = AddStrip(foodIds: ["pizza"])
        strip.dismiss()
        #expect(strip == AddStrip())
    }

    @Test("a food gone from the slot folds the strip, other changes do not")
    func slotChanged() {
        var strip = AddStrip(foodIds: ["rice", "beans"])
        strip.slotChanged(["yoghurt", "rice", "beans"])
        #expect(strip.isShown)
        strip.slotChanged(["yoghurt", "rice"])
        #expect(!strip.isShown)
    }

    @Test("the kcal follows the weight from the last figures: 480 kcal for 200 g, 240 for Demi, 624 for 260 g")
    func liveKcal() {
        var strip = AddStrip(foodIds: ["pizza"])
        #expect(strip.kcal(at: 200) == nil)
        strip.figuresArrived(kcal: 480, quantity: 200)
        #expect(strip.kcal(at: 200) == 480)
        #expect(strip.kcal(at: 100) == 240)
        #expect(strip.kcal(at: 260) == 624)
        // 213 kcal / 100 g, a pack of 355 g: 756.15 rounds half up to 756.
        strip.figuresArrived(kcal: 213, quantity: 100)
        #expect(strip.kcal(at: 355) == 756)
    }

    @Test("figures at no weight, or for several foods, give no live kcal; a new add forgets the last figures")
    func figuresIgnored() {
        var strip = AddStrip(foodIds: ["pizza"])
        strip.figuresArrived(kcal: 480, quantity: 0)
        #expect(strip.kcalPerUnit == nil)
        strip.added(["rice", "beans"])
        strip.figuresArrived(kcal: 200, quantity: 150)
        #expect(strip.kcalPerUnit == nil)
        strip.added(["milk"])
        strip.figuresArrived(kcal: 123, quantity: 246)
        strip.added(["pizza"])
        #expect(strip.kcal(at: 200) == nil)
    }

    @Test("several foods show their sum once every one has its figures")
    func totalKcal() {
        #expect(AddStrip.totalKcal([98, 480.4], isAwaiting: false) == NutrientSum(total: 578.4, minimum: false))
        #expect(AddStrip.totalKcal([98, nil], isAwaiting: true) == nil)
        #expect(AddStrip.totalKcal([], isAwaiting: false) == nil)
        // Answered, and one food has no energy figure: at least 98 kcal.
        #expect(AddStrip.totalKcal([98, nil], isAwaiting: false) == NutrientSum(total: 98, minimum: true))
    }

    @Test("a ticked row opens the slot's latest food with that ingredient")
    func foodToOpenIsTheLatest() {
        let slot: [String?] = ["rice", nil, "pizza", "rice"]
        #expect(foodToOpen(ingredientId: "rice", slotIngredientIds: slot) == 3)
        #expect(foodToOpen(ingredientId: "pizza", slotIngredientIds: slot) == 2)
        #expect(foodToOpen(ingredientId: "salmon", slotIngredientIds: slot) == nil)
    }
}
