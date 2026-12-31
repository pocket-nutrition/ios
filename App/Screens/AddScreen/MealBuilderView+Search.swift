// SPDX-License-Identifier: MPL-2.0

import SwiftUI
import PocketNutritionCore

/// The search field, the catalogue search, and everything that adds a food: into the slot at once, or into the
/// dish being composed (`put`).
extension MealBuilderView {

    // MARK: - The field

    /// The design system's `input` role: an explicit `inkSoft` placeholder (the platform default measured
    /// 1.72:1 on white) and the brand-green focus border. No microphone: dictating is the Dicter tile's
    /// job, and the keyboard has its own dictation for the search.
    var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(theme.foregroundSoft)
            TextField(
                text: $query,
                prompt: Text(Strings.active.searchPlaceholder).foregroundStyle(theme.foregroundSoft)
            ) { EmptyView() }
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .foregroundStyle(theme.foreground)
                .focused($isQueryFocused)
                .submitLabel(.search)
                // The keyboard's "Rechercher" only puts the keyboard away: the search already follows the text.
                .onSubmit { isQueryFocused = false }
                .onChange(of: query) { oldValue, newValue in
                    strip.searched(from: oldValue, to: newValue)
                    scheduleSearch(newValue)
                }
            if isSearching { ProgressView().controlSize(.small) }
            if isTyping {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(theme.foregroundSoft)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Strings.active.addScreenClearSearchA11y)
            }
        }
        .frame(minHeight: 34)
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .pnInput(focused: isQueryFocused, onGround: true)
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .pnHeaderBand(depth: 10)
    }

    // MARK: - The search

    /// Debounced by 300 ms, the sandbox's interval, and cancelling the request in flight: an unaborted
    /// request can resolve after a newer one and overwrite it.
    ///
    /// The previous query's results are dropped at once, not when the new ones land: leaving them up showed
    /// "Poule" while the field read "poulet", confidently the wrong food. The gap is a spinner, not a flash
    /// of "Aucun résultat", which waits for `isSearching` to clear.
    func scheduleSearch(_ text: String, keepingResults: Bool = false) {
        searchTask?.cancel()
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            suggestions = []
            searchedQuery = ""
            searchedLimit = 0
            searchError = nil
            isSearching = false
            // The next search starts on Tout, as a new search does.
            pill = .all
            return
        }
        isSearching = true
        if !keepingResults { suggestions = [] }
        let lang = LanguageSettings.shared.effective
        let limit = searchLimit(for: pill)
        searchTask = Task {
            if !keepingResults {
                try? await Task.sleep(for: .milliseconds(300))
                guard !Task.isCancelled else { return }
            }
            do {
                let found = try await PocketNutritionApi.shared.search(trimmed, lang: lang, limit: limit)
                guard !Task.isCancelled else { return }
                // The corpus rule: collapses the duplicate labels the API returns, pins recipes on top, and
                // prefers the active language once there are enough same-language results. The pills count
                // these rows, so a count always matches the rows listed.
                suggestions = deduplicateByLabel(found.rows, preferLanguage: lang)
                searchedQuery = trimmed
                searchedLimit = limit
                searchError = nil
            } catch {
                guard !Task.isCancelled else { return }
                suggestions = []
                searchError = Strings.active.failureText(error)
            }
            isSearching = false
        }
    }

    /// Vendu en magasin asks the API again with its largest window when the current results came from a smaller
    /// one: the API keeps a fifth of the window for products when curated foods also match, so "poulet"
    /// gives 6 products at the usual 30 and 25 at 50. The rows on screen stay until the answer lands, since
    /// they answer the same text.
    func refetchIfNarrow(for newPill: SearchPill) {
        guard isTyping, searchedLimit < searchLimit(for: newPill) else { return }
        scheduleSearch(query, keepingResults: true)
    }

    // MARK: - Adding

    /// A result's "+": the food goes in at once with its usual portion, and the "+" turns into a tick. The
    /// search stays as it is, so several foods of one search are added one tap each. A recipe unpacks into
    /// its components, one action.
    func add(_ suggestion: IngredientSuggestion) {
        let incoming: [MealIngredient]
        if suggestion.isRecipe {
            incoming = suggestion.recipeRows { rowId(suggestion.ingredientId, $0) }
        } else if let replacing {
            // Chosen for a dictated food: it takes the quantity and the cooking that were said.
            incoming = [suggestion.spokenMealRow(item: replacing.item, id: rowId(suggestion.ingredientId, 0)).row]
        } else {
            incoming = [suggestion.asMealRow(id: rowId(suggestion.ingredientId, 0))]
        }
        put(incoming)
        // After `put`, which remembers the ticks as they were for the strip's "Annuler".
        if suggestion.isRecipe { addedRecipeIds.insert(suggestion.ingredientId) }
    }

    /// A past food, as it was last logged (same quantity, cooking and state).
    func addRecent(_ food: RecentFood) {
        put([food.item.asMealIngredient(id: rowId(food.item.ingredientId ?? "recent", 0))])
    }

    /// A favourite, with the portion it was starred with.
    func addFavourite(_ food: FavouriteFood) {
        put([food.mealItem.asMealIngredient(id: rowId(food.ingredientId, 0))])
    }

    /// A typed "350" (the field) or "Saisie rapide" (the menu): an energy figure with no food behind it.
    func addQuickAdd(_ kcal: Int, fromQuery: Bool) {
        put([.quickAdd(kcal: Double(kcal), id: rowId("quick-add", 0))])
        if fromQuery { query = "" }
    }

    /// One portion of the dish (a quarter of a gratin saved for 4). Into a slot, each food at once, one
    /// action; into a dish being composed, folded into one group with a stepper.
    func apply(_ dish: Dish) {
        var group = DishGroup(dishId: dish.id, name: dish.name, servings: dish.servings, parts: 1, base: [:])
        let rows = dish.items.enumerated().map { index, item -> MealIngredient in
            let row = item.row(id: rowId(item.ingredientId ?? "dish", index))
            group.base[row.id] = item.quantity
            return row.resized(to: scaleDishQuantity(item.quantity, servings: Double(dish.servings), parts: 1))
        }
        guard !rows.isEmpty else { return }
        if mode.isDish { dishGroups.append(group) }
        put(rows)
        appliedDishIds.insert(dish.id)
        shortcuts.markUsed(dish.id)
    }

    /// The row identity Core will not build: it needs a clock, and `PocketNutritionCore` has none by
    /// design, which is also why the `build-meal-ingredient` vectors exclude `id`.
    func rowId(_ ingredientId: String, _ index: Int) -> String {
        "\(ingredientId)-\(Date().timeIntervalSince1970)-\(index)"
    }

    /// Removing a row also forgets its server answer and its place in a dish; the tray closes it if it was
    /// the open one (`MealTray.rowsChanged`).
    func remove(_ id: String) {
        items.removeAll { $0.id == id }
        profileCache.removeValue(forKey: id)
        dishGroups = dishGroups.compactMap { group in
            var group = group
            group.base.removeValue(forKey: id)
            return group.base.isEmpty ? nil : group
        }
    }

    // MARK: - Ticks and stars

    /// Whether a result is in the slot now (or in the dish): its "+" shows as a tick.
    func isAdded(_ suggestion: IngredientSuggestion) -> Bool {
        // While a food is searched for a dictated one, a food the meal already has can be the answer.
        guard replacing == nil else { return false }
        return suggestion.isRecipe
            ? addedRecipeIds.contains(suggestion.ingredientId)
            : isInMeal(ingredientId: suggestion.ingredientId, mealIngredientIds: addedIngredientIds)
    }

    func isAdded(_ item: MealItem) -> Bool {
        guard replacing == nil, let ingredientId = item.ingredientId else { return false }
        return isInMeal(ingredientId: ingredientId, mealIngredientIds: addedIngredientIds)
    }

    /// The ingredient ids the ticks are read from: the slot's foods, live, or the dish's rows.
    private var addedIngredientIds: [String] {
        mode.isDish ? items.map(\.ingredientId) : slotFoods.compactMap(\.ingredientId)
    }

    /// A catalogue result as a favourite: the row its "+" would add, so the star keeps the usual portion.
    /// Nil for a recipe, which unpacks into several foods.
    func favourite(for suggestion: IngredientSuggestion) -> FavouriteFood? {
        guard !suggestion.isRecipe else { return nil }
        return FavouriteFood(item: suggestion.asMealRow(id: "favourite").asMealItem())
    }
}
