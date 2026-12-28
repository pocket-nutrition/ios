// SPDX-License-Identifier: MPL-2.0

import Foundation

// The strip at the top of the add screen's slot bar (variant D+1): the last add, with its name, its
// live kcal and "Annuler", and for one food its portion ladder and weight row. Android has the same rules with
// the same test cases (`AddStrip.kt`, `AddStripTest`).

/// What the strip shows, and when it goes. It holds the ids of the foods the last add put into the slot (as the
/// journal writes them, lower case), never their figures: those are read from the slot as they arrive.
public struct AddStrip: Equatable, Sendable {
    /// The foods of the last add, in the order they were added. Empty: no strip.
    public private(set) var foodIds: [String]
    /// The strip's food's kcal per gram (or millilitre), from its last figures: what makes the kcal live while
    /// its weight changes, before the server has answered for the new weight.
    public private(set) var kcalPerUnit: Double?

    public init(foodIds: [String] = []) {
        self.foodIds = foodIds
        kcalPerUnit = nil
    }

    public var isShown: Bool { !foodIds.isEmpty }

    /// The one food whose portion the strip edits. Nil for an add of several foods (a recipe, a dish, a
    /// dictation), which shows its first line only: a portion ladder means nothing for several foods.
    public var food: String? { foodIds.count == 1 ? foodIds[0] : nil }

    /// An add replaces the strip, whatever it showed.
    public mutating func added(_ ids: [String]) {
        guard !ids.isEmpty else { return }
        foodIds = ids
        kcalPerUnit = nil
    }

    /// The search text changed. A new search (a text that is not blank and not the same once trimmed) folds the
    /// strip; clearing the field does not, so a quick add typed as "350" keeps its strip.
    public mutating func searched(from old: String, to new: String) {
        let trimmed = new.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed != old.trimmingCharacters(in: .whitespacesAndNewlines) else { return }
        self = AddStrip()
    }

    /// "Annuler" or "OK" in the strip, or "Terminé".
    public mutating func dismiss() {
        self = AddStrip()
    }

    /// The slot's foods changed: once one of the strip's foods is gone (deleted from the tray or from its sheet), the
    /// add it describes is no longer whole and the strip folds.
    public mutating func slotChanged(_ ids: [String]) {
        guard isShown, !foodIds.allSatisfy(ids.contains) else { return }
        self = AddStrip()
    }

    /// The server's figures for the strip's food at `quantity`. A zero or negative quantity tells nothing.
    public mutating func figuresArrived(kcal: Double, quantity: Double) {
        guard food != nil, quantity > 0 else { return }
        kcalPerUnit = kcal / quantity
    }

    /// The strip's food's kcal at `quantity`, from its last figures; nil until the server has answered once.
    public func kcal(at quantity: Double) -> Int? {
        kcalPerUnit.map { roundHalfUp($0 * quantity) }
    }

    /// The first line's kcal for several foods: their sum (`nutrientSum`) once the server has answered for every
    /// one, else nil. A nil figure is a food with no known energy.
    public static func totalKcal(_ figures: [Double?], isAwaiting: Bool) -> NutrientSum? {
        guard !figures.isEmpty, !isAwaiting else { return nil }
        return nutrientSum(figures)
    }
}

/// The food a tap on a ticked result row opens: the slot's latest food with that ingredient, by
/// position in `slotIngredientIds` (the slot's foods in their order). Nil when none matches.
public func foodToOpen(ingredientId: String, slotIngredientIds: [String?]) -> Int? {
    slotIngredientIds.lastIndex { $0 == ingredientId }
}
