// SPDX-License-Identifier: MPL-2.0

import SwiftUI
import PocketNutritionCore

/// What the add screen lists, by state (meal-logging decision 12): the phone's data while the field is
/// empty (tabs Récents · Favoris · Mes plats), the catalogue and the matching dishes while typing (pills
/// Tout · Aliments · Vendu en magasin · Mes plats).
extension MealBuilderView {

    // MARK: - Field empty

    @ViewBuilder
    var emptyFieldContent: some View {
        let t = Strings.active
        captureTiles
        Picker(selection: $emptyTab) {
            Text(t.addScreenTabRecents).tag(EmptyTab.recents)
            Text(t.addScreenTabFavourites).tag(EmptyTab.favourites)
            Text(t.addScreenTabDishes).tag(EmptyTab.dishes)
        } label: {
            EmptyView()
        }
        .pickerStyle(.segmented)
        .accessibilityIdentifier("add-tabs")
        switch emptyTab {
        case .recents: recentsTab
        case .favourites: favouritesTab
        case .dishes: dishesTab
        }
    }

    /// "Hier au déjeuner" (yesterday's foods for this slot, replacing the old "Comme hier"), then "Souvent
    /// au déjeuner".
    @ViewBuilder
    private var recentsTab: some View {
        let t = Strings.active
        let sections = store.recentSections(for: slot, limit: 8)
        if sections.yesterday.isEmpty && sections.usually.isEmpty {
            emptyLine(t.mealBuilderEmpty)
        }
        if !sections.yesterday.isEmpty {
            AddSection(title: t.recentsYesterday(slot)) { rows(sections.yesterday) { recentRow($0) } }
        }
        if !sections.usually.isEmpty {
            AddSection(title: t.recentsTitle(slot)) { rows(sections.usually) { recentRow($0) } }
        }
    }

    @ViewBuilder
    private var favouritesTab: some View {
        let favourites = shortcuts.starredFoods
        if favourites.isEmpty {
            emptyLine(Strings.active.addScreenFavouritesEmpty)
        } else {
            AddSection(title: nil) { rows(favourites) { favouriteRow($0) } }
        }
    }

    @ViewBuilder
    private var dishesTab: some View {
        let dishes = shortcuts.dishesByRelevance
        if dishes.isEmpty {
            emptyLine(Strings.active.dishesEmptyTitle)
        } else {
            AddSection(title: nil) { rows(dishes) { dishRow($0) } }
        }
    }

    // MARK: - Typing

    @ViewBuilder
    var typingContent: some View {
        let t = Strings.active
        let dishes = matchingDishes
        let favourites = matchingFavourites
        let counts = searchFilterCounts(
            query: query, productTypes: shownSuggestions.map(\.productType), dishNames: shortcuts.dishes.map(\.name))
        pills(counts)
        // A dish keeps foods, never a typed energy figure.
        if !mode.isDish, let kcal = parseQuickAddKcal(query) {
            AddSection(title: nil) {
                // Its title already says "Ajouter 350 kcal": the "+" reads it as it is, not "Ajouter Ajouter…".
                AddRow(
                    thumbnail: .symbol("bolt.fill"), title: t.quickAddRow(kcal), detail: t.quickAddNote,
                    isAdded: false, addA11yLabel: t.quickAddRow(kcal), onAdd: { addQuickAdd(kcal, fromQuery: true) })
            }
        }
        let catalogue = catalogueResults(shownSuggestions, pill: pill) { $0.productType }
        switch pill {
        case .all:
            if !dishes.isEmpty || !favourites.isEmpty {
                AddSection(title: t.addScreenSectionOnPhone) {
                    rows(dishes) { dishRow($0) }
                    if !dishes.isEmpty && !favourites.isEmpty { rowDivider }
                    rows(favourites) { favouriteRow($0) }
                }
            }
            toutCatalogue(catalogue)
        case .dishes:
            if !dishes.isEmpty {
                AddSection(title: t.addScreenPillDishes) { rows(dishes) { dishRow($0) } }
            }
        case .foods, .products:
            catalogueSection(catalogue)
        }
        let listsNothing = switch pill {
        case .all: catalogue.isEmpty && dishes.isEmpty && favourites.isEmpty
        case .dishes: dishes.isEmpty
        case .foods, .products: catalogue.isEmpty
        }
        searchStatus(isEmpty: listsNothing && (mode.isDish || parseQuickAddKcal(query) == nil))
    }

    /// The results answering the text in the field; nothing while a new text's answer is pending.
    private var shownSuggestions: [IngredientSuggestion] {
        searchedQuery == query.trimmingCharacters(in: .whitespacesAndNewlines) ? suggestions : []
    }

    /// Dishes whose name matches the typed text (`dish-name-match`), starred ones first.
    private var matchingDishes: [Dish] {
        shortcuts.dishesByRelevance.filter { dishNameMatches(name: $0.name, query: query) }
    }

    private var matchingFavourites: [FavouriteFood] {
        shortcuts.starredFoods.filter { dishNameMatches(name: $0.label, query: query) }
    }

    /// Tout's catalogue in two sections (T3, `tout-sections`): "Aliments", then "Vendu en magasin"
    /// with the first two products and "Voir les N produits ›", which selects that pill. An empty one is hidden.
    @ViewBuilder
    private func toutCatalogue(_ catalogue: [IngredientSuggestion]) -> some View {
        let t = Strings.active
        let sections = toutSections(catalogue) { $0.productType }
        if !sections.foods.isEmpty {
            AddSection(title: t.addScreenPillFoods) { rows(sections.foods) { suggestionRow($0) } }
        }
        if !sections.products.isEmpty {
            AddSection(title: t.addScreenPillProducts) {
                rows(sections.products) { suggestionRow($0, showsProductBadge: false) }
                if let count = sections.seeAllProducts {
                    Divider().overlay(PnColor.inkLine)
                    seeAllProductsRow(count)
                }
            }
        }
    }

    /// "Voir les 12 produits ›": the products pill, as tapping it would.
    private func seeAllProductsRow(_ count: Int) -> some View {
        Button {
            pill = .products
            isQueryFocused = false
        } label: {
            HStack {
                Text(Strings.active.addScreenSeeAllProducts(count))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(PnColor.brandLeafDeep)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(PnColor.brandLeafDeep)
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("see-all-products")
    }

    @ViewBuilder
    private func catalogueSection(_ catalogue: [IngredientSuggestion]) -> some View {
        if !catalogue.isEmpty {
            AddSection(title: Strings.active.addScreenSectionCatalogue) { rows(catalogue) { suggestionRow($0) } }
        }
    }

    /// "Aucun résultat" once the answer is in and nothing is listed, or the error of a failed search.
    @ViewBuilder
    private func searchStatus(isEmpty: Bool) -> some View {
        if let searchError {
            Text(Strings.active.errorsPrefix(searchError))
                .font(.footnote)
                .foregroundStyle(PnColor.onSoftBad)
                .padding(.horizontal, 4)
        } else if isEmpty && !isSearching && searchedQuery == query.trimmingCharacters(in: .whitespacesAndNewlines) {
            emptyLine(Strings.active.searchNoResults)
        }
    }

    /// Tout · Aliments · Vendu en magasin · Mes plats, each with its count. A pill at 0 stays in place, dimmed,
    /// so the pills never move while typing. The row's right edge fades into the page, so a pill that runs past
    /// it reads as "scrolls" rather than as cut.
    private func pills(_ counts: SearchFilterCounts) -> some View {
        let t = Strings.active
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(SearchPill.allCases, id: \.self) { candidate in
                    let name = switch candidate {
                    case .all: t.addScreenPillAll
                    case .dishes: t.addScreenPillDishes
                    case .foods: t.addScreenPillFoods
                    case .products: t.addScreenPillProducts
                    }
                    pillButton(name: name, count: counts.count(candidate), isSelected: pill == candidate) {
                        pill = candidate
                        // A filter is chosen to look at the results: the keyboard goes, the query stays.
                        isQueryFocused = false
                    }
                }
            }
            .padding(.vertical, 2)
        }
        .scrollClipDisabled()
        .overlay(alignment: .trailing) {
            // Over the screen's last 16 pt, where the unclipped row runs to the edge, and a little before it.
            LinearGradient(
                colors: [PnColor.surfacePaper.opacity(0), PnColor.surfacePaper], startPoint: .leading,
                endPoint: .trailing)
                .frame(width: Self.pillFadeWidth)
                .offset(x: 16)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .accessibilityIdentifier("add-pills")
    }

    /// The fade at the pill row's right edge.
    private static var pillFadeWidth: CGFloat { 28 }

    private func pillButton(name: String, count: Int, isSelected: Bool, action: @escaping () -> Void) -> some View {
        let isDimmed = count == 0 && !isSelected
        return Button(action: action) {
            HStack(spacing: 5) {
                Text(name).font(.subheadline.weight(isSelected ? .semibold : .regular))
                Text("\(count)").font(.caption2.monospacedDigit())
            }
            // 8, not 11: with the counts, "Vendu en magasin" third still ends well inside a 375 pt screen.
            .padding(.horizontal, 8)
            .padding(.vertical, 8)
            .foregroundStyle(isSelected ? PnRole.filterPillActiveForeground : PnRole.filterPillIdleForeground)
            .background(
                Capsule().fill(isSelected ? PnRole.filterPillActiveBackground : PnRole.filterPillIdleBackground))
            .overlay(
                Capsule().stroke(
                    isSelected ? PnRole.filterPillActiveBorderColor : PnRole.filterPillIdleBorderColor, lineWidth: 1))
            .opacity(isDimmed ? 0.45 : 1)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Strings.active.addScreenPillA11y(filter: name, count: count))
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

    // MARK: - Rows

    private func suggestionRow(_ suggestion: IngredientSuggestion, showsProductBadge: Bool = true) -> some View {
        let favourite = favourite(for: suggestion)
        return AddRow(
            suggestion: suggestion,
            isStarred: favourite.map { shortcuts.isFavourite($0.key) },
            isAdded: isAdded(suggestion),
            showsProductBadge: showsProductBadge,
            onStar: { if let favourite { shortcuts.toggleFavourite(favourite) } },
            // A recipe went in as its components: nothing single to open.
            onOpen: suggestion.isRecipe ? nil : { openAdded(ingredientId: suggestion.ingredientId) },
            onAdd: { add(suggestion) })
    }

    private func recentRow(_ food: RecentFood) -> some View {
        let favourite = FavouriteFood(item: food.item)
        return AddRow(
            thumbnail: .letter(food.item.label), title: food.item.label,
            detail: Strings.active.recentDetail(
                quantity: food.item.quantityG, portionUnit: food.item.portion?.unit, method: food.item.cookingMethod),
            isStarred: shortcuts.isFavourite(food.key), isAdded: isAdded(food.item),
            onStar: { if let favourite { shortcuts.toggleFavourite(favourite) } },
            onOpen: food.item.ingredientId.map { id in { openAdded(ingredientId: id) } },
            onAdd: { addRecent(food) })
    }

    /// "125 g · votre portion": the portion it was starred with.
    private func favouriteRow(_ food: FavouriteFood) -> some View {
        let lang = LanguageSettings.shared.effective
        let weight = "\(formatNumber(food.quantity, lang: lang)) \(food.unit == "ml" ? "mL" : "g")"
        return AddRow(
            thumbnail: .letter(food.label), title: food.label,
            detail: "\(weight) · \(Strings.active.addScreenYourPortion)",
            isStarred: true, isAdded: isAdded(food.mealItem),
            onStar: { shortcuts.toggleFavourite(food) },
            onOpen: { openAdded(ingredientId: food.ingredientId) },
            onAdd: { addFavourite(food) })
    }

    /// A dish: one portion goes in with "+", folded into a group the tray rescales (½ · 1 · 1½ · 2). Long
    /// press to delete it; the dish's own screen in Mes plats is the main place for that.
    private func dishRow(_ dish: Dish) -> some View {
        let t = Strings.active
        return AddRow(
            thumbnail: .dish, title: dish.name,
            detail: t.dishesIngredients(dish.items.count),
            isStarred: shortcuts.isFavourite(MealShortcutsStore.dishKey(dish.id)),
            isAdded: appliedDishIds.contains(dish.id),
            onStar: { shortcuts.toggleFavourite(dish: dish.id) },
            dishKcal: DishKcalFigure(portionKcal: dish.portionKcal),
            onAdd: { apply(dish) })
        .contextMenu {
            Button(t.dishDelete, role: .destructive) { shortcuts.delete(dish.id) }
        }
    }

    /// Rows on one card, with a hairline between them.
    private func rows<Element, Row: View>(
        _ elements: [Element], @ViewBuilder row: @escaping (Element) -> Row
    ) -> some View {
        // By position: the rows hold no state of their own, and two catalogue results may share an id.
        ForEach(Array(elements.enumerated()), id: \.offset) { index, element in
            if index > 0 { rowDivider }
            row(element)
        }
    }

    private var rowDivider: some View {
        Divider().overlay(PnColor.inkLine).padding(.leading, 70)
    }

    private func emptyLine(_ text: String) -> some View {
        Text(text)
            .font(.subheadline)
            .foregroundStyle(PnColor.inkSoft)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 24)
    }
}
