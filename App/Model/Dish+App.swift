// SPDX-License-Identifier: MPL-2.0

import Foundation
import PocketNutritionCore

// Bridges Core's `Dish` (the rules, tested in Core) to the shapes the app works in: the add screen's rows,
// the journal's items, and `POST /nutrition`.

extension DishItem {

    /// A row of the add screen, saved into a dish: its quantity in its own unit, and its portion. A row
    /// rebuilt from a dish food keeps that food's id, so saving unchanged foods keeps the dish's cache.
    init(row: MealIngredient) {
        self.init(
            id: UUID(uuidString: row.id) ?? UUID(), ingredientId: row.catalogueId, label: row.label,
            quantity: row.quantity, unit: row.unit, cookingMethod: row.cookingMethod,
            measuredState: row.measuredState, portion: ItemPortion(row: row))
    }

    /// A logged food ("Enregistrer comme plat" from the Journal). Nil for a quick add, which has no food.
    init?(item: MealItem) {
        guard !item.isQuickAdd else { return nil }
        self.init(
            ingredientId: item.ingredientId, label: item.label, quantity: item.quantityG,
            unit: item.portion?.unit ?? "g", cookingMethod: item.cookingMethod, measuredState: item.measuredState,
            portion: item.portion)
    }

    /// One item of a `POST /nutrition` request, in the food's own unit.
    func asRequest() -> FoodItemRequest {
        FoodItemRequest(
            name: label, quantity: quantity, unit: unit, cookingMethod: cookingMethod,
            measuredState: measuredState, ingredientId: ingredientId)
    }
}

extension Array where Element == MealItem {
    /// The whole energy of logged foods, from the API's answer kept with each one: nil unless every food
    /// kept it, since a partial sum would read as the dish's kcal.
    var loggedKcalTotal: NutrientSum? {
        let foods = filter { !$0.isQuickAdd }
        guard !foods.isEmpty, foods.allSatisfy({ $0.macros != nil }) else { return nil }
        return dishKcalTotal(itemKcal: foods.map { $0.macros?.energyKcal })
    }
}

/// The API's answer for a dish's foods: Mes plats' kcal per portion, the detail's per-food kcal and the
/// meal a dish is added to all come from `POST /nutrition`, never from embedded data.
enum DishNutrition {

    /// Each food's profile, in the dish's order.
    static func analyse(_ items: [DishItem]) async throws -> [NutritionalProfile] {
        guard !items.isEmpty else { return [] }
        return try await PocketNutritionApi.shared.analyse(items.map { $0.asRequest() })
    }

    /// The whole dish's energy from that answer (`dishKcalTotal`), a minimum when it could not compute them all.
    static func kcalTotal(_ profiles: [NutritionalProfile]) -> NutrientSum? {
        dishKcalTotal(itemKcal: profiles.map(\.totals.energyKcal))
    }

    /// Asks the API for every dish whose kcal per portion is unknown (older dishes, edited ones), one dish
    /// at a time, and caches each answer. A failure leaves "—" and is tried again next time.
    @MainActor
    static func refreshUnknown(in store: MealShortcutsStore) async {
        for dish in store.dishes where dish.kcalPerPortion == nil && !dish.items.isEmpty {
            guard !Task.isCancelled else { return }
            guard let profiles = try? await analyse(dish.items) else { continue }
            store.cacheKcal(
                of: dish.id, total: kcalTotal(profiles), answeredItems: dish.items, answeredServings: dish.servings)
        }
    }
}
