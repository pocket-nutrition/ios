// SPDX-License-Identifier: MPL-2.0

import Foundation

// From a food as it was dictated (or seen on a photo) to the row that goes into the meal: whether it may be
// added without asking, and what its spoken quantity and cooking do to the row.

extension RecognitionItem {
    /// The position of the candidate that may be added without asking: the spoken name is exactly one of its
    /// names and it is a plain ingredient. Anything else, a packaged product included, is a guess the person
    /// checks first. A result from a worker that does not say so has none.
    public var sureCandidateIndex: Int? {
        candidates.firstIndex { $0.exactMatch == true && $0.productType == "ingredient" && !$0.isProduct }
    }
}

/// A dictated food as a meal row.
public struct SpokenRow: Equatable, Sendable {
    public let row: MealIngredient
    /// No usable quantity was said: the row holds the food's usual portion.
    public let isUsualPortion: Bool

    public init(row: MealIngredient, isUsualPortion: Bool) {
        self.row = row
        self.isUsualPortion = isUsualPortion
    }
}

/// The row of a dictated food: what the search's "+" adds, with the spoken cooking and quantity.
///
/// Nil when the server's data is not enough to build it without inventing a weight or a cooking.
public func spokenRow(item: RecognitionItem, suggestion: IngredientSuggestion, id: String) -> SpokenRow? {
    // A product is eaten as sold: its cooking is never asked, so a spoken one is not applied either.
    let method = suggestion.isProduct ? nil : item.cookingMethod.flatMap { cookingMethods.contains($0) ? $0 : nil }
    let portion = portionSaid(suggestion, as: method)
    guard var row = buildMealIngredient(AddItem(suggestion: portion, cookingMethod: method), id: id) else {
        return nil
    }
    row.isIndustrialProduct = suggestion.isProduct
    return withSpokenQuantity(row, item: item)
}

/// `row`, at its usual portion, with the quantity said for it:
///
/// - grams weigh the food in the state its usual portion is weighed in, the state of `row`: "200 g de riz" is
///   200 g of cooked rice;
/// - a count applies to a food counted by the piece;
/// - millilitres apply to a food measured by volume, or with a unit whose volume and weight are known.
///
/// Any other quantity is as if none had been said.
public func withSpokenQuantity(_ row: MealIngredient, item: RecognitionItem) -> SpokenRow {
    guard let quantity = item.quantity, quantity.isFinite, quantity > 0 else {
        return SpokenRow(row: row, isUsualPortion: true)
    }
    var spoken = row
    switch item.unit {
    case "g":
        spoken.quantity = quantity
        spoken.unit = "g"
        spoken.displayUnit = "g"
        spoken.selectedUnit = nil
        spoken.portionFactor = 0
    case "piece":
        guard row.servingMode == "item", row.basePortionG > 0, row.unit == "g",
              let one = row.servingUnits.first(where: \.isItem)?.grams, one > 0
        else { return SpokenRow(row: row, isUsualPortion: true) }
        spoken = selectPortion(row, factor: quantity * one / portionWeight(row, factor: 1))
    case "ml":
        if row.unit == "ml" {
            spoken.quantity = quantity
        } else if let measure = row.servingUnits.first(where: { $0.volumeMl > 0 && $0.grams > 0 }) {
            spoken.quantity = Double(roundHalfUp(quantity * measure.grams / measure.volumeMl))
        } else {
            return SpokenRow(row: row, isUsualPortion: true)
        }
        spoken.portionFactor = 0
    default:
        return SpokenRow(row: row, isUsualPortion: true)
    }
    return SpokenRow(row: spoken, isUsualPortion: false)
}

/// The suggestion for a food said with `method`. Only a food said raw needs a change, when its usual portion
/// is weighed cooked: the row is then weighed raw, so the portion becomes the raw weight of the same food. In
/// every other case `buildMealIngredient` keeps the portion in the state the server gives it.
private func portionSaid(_ suggestion: IngredientSuggestion, as method: String?) -> IngredientSuggestion {
    guard method == "raw", suggestion.portionMeasuredState == "cooked", suggestion.displayUnit != "ml",
          let serving = suggestion.servingG
    else { return suggestion }
    let usual = cookingMethodFor(suggestion.typicalState) ?? "raw"
    let factor = resolveYieldFactor(suggestion.yieldFactors ?? [:], method: usual)
    return suggestion.with(servingG: Double(roundHalfUp(serving / factor)))
}

extension IngredientSuggestion {
    fileprivate func with(servingG: Double) -> IngredientSuggestion {
        IngredientSuggestion(
            ingredientId: ingredientId, label: label, lang: lang, servingG: servingG, displayUnit: displayUnit,
            typicalState: typicalState, portionMeasuredState: portionMeasuredState, canEatRaw: canEatRaw,
            canEatCooked: canEatCooked, yieldFactors: yieldFactors, productType: productType,
            servingMode: servingMode, servingUnits: servingUnits, imageUrl: imageUrl, brand: brand,
            foodGroup: foodGroup, recipeComponents: recipeComponents)
    }
}
