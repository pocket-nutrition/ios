// SPDX-License-Identifier: MPL-2.0

import Foundation
import Observation
import PocketNutritionCore

/// The foods of the dictations and photos the add screen is showing: each is looked up by its id and becomes the
/// row the search's "+" would add, with what was said for it. The ones the app is sure of (`sureCandidateIndex`)
/// are handed back to be added; the others wait here, under "À vérifier", until the person adds or ignores them.
///
/// State of one opening of the screen. What must outlive it, the foods already handled, is on the capture itself
/// (`RecognitionEntry.handledItems`).
@MainActor
@Observable
final class CaptureReview {

    /// One food waiting in "À vérifier".
    struct Food: Identifiable {
        enum State: Equatable {
            case looking
            case found(IngredientSuggestion)
            /// Nothing was proposed for these words.
            case noCandidate
            /// The proposed food is not in the catalogue.
            case notInCatalogue
            /// No answer from the server: may work next time.
            case lookupFailed
        }

        let captureId: String
        let index: Int
        let item: RecognitionItem
        /// The candidate picked, by position: the best one until the person takes another.
        var choice: Int
        var state: State
        /// The row "+" adds, as the person has edited it. Nil until found, and for a recipe, which goes in as its
        /// components.
        var row: MealIngredient?
        var isUsualPortion = false

        var id: String { "\(captureId)#\(index)" }
        var candidate: RecognitionCandidate? { item.candidates.indices.contains(choice) ? item.candidates[choice] : nil }
        var suggestion: IngredientSuggestion? {
            if case .found(let suggestion) = state { suggestion } else { nil }
        }
    }

    /// A food added without asking, listed while the screen is open.
    struct Added: Identifiable {
        /// Its record in the journal.
        let id: String
        let meal: CaptureMeal
        let isPhoto: Bool
        /// The portion it was added with when no quantity was said. The mark goes once the quantity is another.
        let usualQuantity: Double?
    }

    private(set) var foods: [Food] = []
    private(set) var added: [Added] = []

    typealias Lookup = @Sendable (_ id: String, _ lang: String) async throws -> IngredientDetail?
    @ObservationIgnored private let lookup: Lookup

    init(lookup: @escaping Lookup = { try await PocketNutritionApi.shared.ingredientDetail($0, lang: $1) }) {
        self.lookup = lookup
    }

    /// Lists a capture's open foods and looks them all up. Returns the ones to add at once: sure, and with a row
    /// built from the server's own data. They stay listed until `remove`.
    func open(_ entry: RecognitionEntry, lang: String) async -> [Food] {
        guard let items = entry.result?.items else { return [] }
        let open = entry.openItems.map { index in
            Food(
                captureId: entry.localId, index: index, item: items[index],
                choice: items[index].sureCandidateIndex ?? 0, state: .looking)
        }
        foods.append(contentsOf: open)
        await withTaskGroup(of: Void.self) { group in
            for food in open { group.addTask { await self.resolve(food.id, lang: lang) } }
        }
        return open.compactMap { listed in
            guard let food = food(listed.id), food.choice == food.item.sureCandidateIndex, let suggestion = food.suggestion,
                  spokenRow(item: food.item, suggestion: suggestion, id: food.id) != nil
            else { return nil }
            return food
        }
    }

    func food(_ id: String) -> Food? { foods.first { $0.id == id } }

    /// Another of the proposed foods, with the same spoken quantity and cooking.
    func choose(_ choice: Int, for id: String, lang: String) async {
        guard let index = foods.firstIndex(where: { $0.id == id }), foods[index].choice != choice else { return }
        foods[index].choice = choice
        await resolve(id, lang: lang)
    }

    /// Looks the picked candidate up, again when the last answer failed.
    func resolve(_ id: String, lang: String) async {
        guard let start = foods.firstIndex(where: { $0.id == id }) else { return }
        let food = foods[start]
        foods[start].state = .looking
        foods[start].row = nil
        let state = await state(of: food, lang: lang)
        // Another choice may have been made meanwhile: its own lookup answers for it.
        guard let index = foods.firstIndex(where: { $0.id == id }), foods[index].choice == food.choice else { return }
        foods[index].state = state
        guard case .found(let suggestion) = state, !suggestion.isRecipe else { return }
        let spoken = suggestion.spokenMealRow(item: food.item, id: food.id)
        foods[index].row = spoken.row
        foods[index].isUsualPortion = spoken.isUsualPortion
    }

    private func state(of food: Food, lang: String) async -> Food.State {
        guard let candidate = food.candidate else { return .noCandidate }
        // The id comes from the server and becomes a URL path segment: anything else is never looked up.
        guard isValidIngredientId(candidate.ingredientId) else { return .notInCatalogue }
        do {
            let detail = try await lookup(candidate.ingredientId, lang)
            guard let suggestion = detail?.asSuggestion(
                id: candidate.ingredientId, fallbackLabel: candidate.name, lang: lang),
                // A recipe with no component has nothing to add.
                !suggestion.isRecipe || !suggestion.recipeRows(id: { "\($0)" }).isEmpty
            else { return .notInCatalogue }
            return .found(suggestion)
        } catch {
            return .lookupFailed
        }
    }

    func edit(_ id: String, row: MealIngredient) {
        guard let index = foods.firstIndex(where: { $0.id == id }), let before = foods[index].row else { return }
        foods[index].row = row
        if row.quantity != before.quantity { foods[index].isUsualPortion = false }
    }

    /// The food was added or ignored: it leaves the list.
    func remove(_ id: String) {
        foods.removeAll { $0.id == id }
    }

    func remember(_ added: [Added]) {
        self.added.append(contentsOf: added)
    }
}

extension CaptureReview.Food {
    /// The rows "+" puts in the meal: one, or a recipe's components.
    var rows: [MealIngredient] {
        if let row { return [row] }
        return suggestion?.recipeRows { "\(id)-\($0)" } ?? []
    }
}

extension IngredientSuggestion {
    /// The row of a dictated food. Where the server's data is not enough (`spokenRow` is nil) it is the one the
    /// search's "+" adds, visible and editable: only a food the person checks gets there.
    func spokenMealRow(item: RecognitionItem, id: String) -> SpokenRow {
        spokenRow(item: item, suggestion: self, id: id) ?? withSpokenQuantity(asMealRow(id: id), item: item)
    }

    /// A recipe's components as rows. Empty for a recipe the server gives no component for.
    func recipeRows(id: (Int) -> String) -> [MealIngredient] {
        unpackRecipe(self).enumerated().compactMap { index, item in
            buildMealIngredient(item, id: id(index))?.lockedToRawIfIndustrial(isProduct: item.suggestion.isProduct)
        }
    }
}

extension IngredientDetail {
    /// The food as a search result, so a dictated food is built the way the search builds one. Nil when there is
    /// no name to show.
    func asSuggestion(id: String, fallbackLabel: String?, lang: String) -> IngredientSuggestion? {
        guard let label = pickLocalized(names, preferring: lang) ?? fallbackLabel else { return nil }
        // The by-id answer leaves a product's state out; a product is eaten as sold, as its search result says.
        let state = typicalState ?? (productType == "off_product" ? "raw" : nil)
        return IngredientSuggestion(
            ingredientId: id, label: label, lang: lang, servingG: servingG ?? referenceWeightG,
            displayUnit: displayUnit, typicalState: state, portionMeasuredState: portionMeasuredState,
            canEatRaw: canEatRaw, canEatCooked: canEatCooked, yieldFactors: yieldFactors, productType: productType,
            servingMode: servingMode, servingUnits: servingUnits, imageUrl: imageUrl, brand: brand,
            foodGroup: foodGroup, recipeComponents: recipeComponents)
    }
}
