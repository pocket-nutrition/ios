// SPDX-License-Identifier: MPL-2.0

import Testing

import PocketNutritionCore

/// The quick-portion buttons, "Half", "1 Serving", "Double" (`docs/SPECIFICATION.md` §7.10).
///
/// Pins a live bug: on a row weighed after cooking, "1 Serving" set the raw reference weight (grilled
/// salmon: 122 g, where the cooked serving is 111 g) and then no button lit up, because the lit state
/// was computed through the yield and the tap was not. Same cases as Android's `PortionLadderTest`, so
/// the two apps give the same weight for the same tap.
@Suite("select portion")
struct SelectPortionTests {

    static let factors: [Double] = [0.5, 1, 2]

    private func salmon(
        measuredState: String, cookingMethod: String = "grilled", quantity: Double = 140,
        yieldFactors: [String: Double] = ["grilled": 0.91, "boiled": 0.86]
    ) -> MealIngredient {
        MealIngredient(
            id: "row",
            label: "saumon",
            ingredientId: "salmon",
            cookingMethod: cookingMethod,
            quantity: quantity,
            unit: "g",
            measuredState: measuredState,
            basePortionG: 122,
            portionFactor: 0,
            servingUnits: [],
            selectedUnit: nil,
            unitCount: 1,
            displayUnit: "g",
            canEatRaw: nil,
            yieldFactors: yieldFactors,
            imageUrl: nil,
            servingMode: nil
        )
    }

    @Test("one serving of a food weighed after cooking is the cooked weight")
    func cookedServing() {
        let row = selectPortion(salmon(measuredState: "cooked"), factor: 1)

        #expect(row.quantity == 111)
        #expect(row.portionFactor == 1)
    }

    @Test("the cooked weight follows the row's own cooking method")
    func cookedServingFollowsMethod() {
        #expect(selectPortion(salmon(measuredState: "cooked", cookingMethod: "boiled"), factor: 1).quantity == 105)
    }

    @Test("one serving of a food weighed before cooking is the reference weight")
    func rawServing() {
        let row = selectPortion(salmon(measuredState: "raw"), factor: 1)

        #expect(row.quantity == 122)
        #expect(row.portionFactor == 1)
    }

    @Test("half and double scale the same way, rounded half up")
    func halfAndDouble() {
        #expect(selectPortion(salmon(measuredState: "cooked"), factor: 0.5).quantity == 56) // 55.51
        #expect(selectPortion(salmon(measuredState: "cooked"), factor: 2).quantity == 222) // 222.04
        #expect(selectPortion(salmon(measuredState: "raw"), factor: 0.5).quantity == 61)
        #expect(selectPortion(salmon(measuredState: "raw"), factor: 2).quantity == 244)
    }

    @Test("a raw food and a food with no known yield keep the reference weight")
    func noConversion() {
        let raw = salmon(measuredState: "raw", cookingMethod: "raw")
        let noYield = salmon(measuredState: "cooked", yieldFactors: [:])

        #expect(selectPortion(raw, factor: 1).quantity == 122)
        #expect(selectPortion(noYield, factor: 1).quantity == 122)
    }

    @Test("the button that was tapped is the one that lights up", arguments: ["raw", "cooked"], SelectPortionTests.factors)
    func tappedButtonLights(state: String, factor: Double) {
        let row = selectPortion(salmon(measuredState: state), factor: factor)

        #expect(Self.factors.filter { isPortionActive(row, factor: $0) } == [factor])
    }

    @Test("a weight near the cooked serving lights it up, the raw reference weight does not")
    func activeWindow() {
        #expect(isPortionActive(salmon(measuredState: "cooked", quantity: 113), factor: 1))
        #expect(!isPortionActive(salmon(measuredState: "cooked", quantity: 122), factor: 1))
        #expect(isPortionActive(salmon(measuredState: "raw", quantity: 122), factor: 1))
    }
}
