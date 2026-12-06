// SPDX-License-Identifier: MPL-2.0

/// What a multiplier's portion ("Half", "1 Serving", "Double") weighs on this row: the base portion
/// times `factor`, through the yield when the row is weighed after cooking, since the base portion is
/// always a raw weight.
///
/// The one figure both the tap (`selectPortion`) and the lit state (`isPortionActive`) read, so a
/// button that was just tapped is the one that lights up. Unrounded, like `stepRawWeight`: rounding
/// happens once, where the weight is stored.
public func portionWeight(_ ingredient: MealIngredient, factor: Double) -> Double {
    let raw = ingredient.basePortionG * factor
    guard ingredient.measuredState == "cooked" else { return raw }
    return raw * resolveYieldFactor(ingredient.yieldFactors, method: ingredient.cookingMethod)
}

/// The row after a tap on a multiplier (the sandbox's `selectPortion`, `docs/SPECIFICATION.md` §7.10
/// and §10.5; Android's `withPortion`).
///
/// It puts the row back *on* the ladder, so the factor is recorded as well as the weight. The two must
/// move together: a weight without its factor is a row `applyMethodChange` can no longer rescale.
public func selectPortion(_ ingredient: MealIngredient, factor: Double) -> MealIngredient {
    // A copy: struct value semantics mean the caller's row is untouched. See the note on MealIngredient.
    var updated = ingredient
    updated.portionFactor = factor
    updated.quantity = Double(roundHalfUp(portionWeight(ingredient, factor: factor)))
    return updated
}

/// Whether the current weight already *is* this multiplier's portion, within `docs/SPECIFICATION.md`
/// §7.10's tolerance, `max(2 g, 4 %)` of the target, so a grilled row's "1 Serving" lights up against
/// the grilled weight, not the raw one.
public func isPortionActive(_ ingredient: MealIngredient, factor: Double) -> Bool {
    let target = portionWeight(ingredient, factor: factor)
    let tolerance = max(2, target * 0.04)
    return abs(ingredient.quantity - target) <= tolerance
}
