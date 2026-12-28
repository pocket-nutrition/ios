// SPDX-License-Identifier: MPL-2.0

import Foundation
import Observation
import PocketNutritionCore

/// What makes logging fast: saved dishes, and the ★ favourites on dishes and on foods.
///
/// Local only, by decision (2026-11-02, kept by meal-logging decision 6): dishes and favourites are "made
/// on the phone". A JSON file beside the journal, written atomically. Not synced through the vault; the
/// shared dish file (meal-logging step 7) is how they move.
///
/// FAVOURITES (meal-logging decision 4). The ★ "Épingler" of the old builder became "Favori": the same file,
/// the same `pinned` keys (`dish:<id>`, `food:<id>|<method>|<state>`). Any catalogue food can now be
/// starred, and a starred food keeps the portion it was starred with (`favourites`, file version 2), so the
/// Favoris tab adds it in one tap and the dish file can export it. Pins made before version 2 get the
/// portion of the food's latest use in the journal at launch (`migrateFavourites`).
///
/// DISHES (meal-logging step 6). `Dish` and its rules live in Core (`Dishes.swift`), tested there. File
/// version 3 stores each dish food's unit beside its quantity, outside `portion`; versions 1 and 2 read it
/// from the portion, else grams, and are rewritten as version 3 on the next change. Each dish also keeps
/// its kcal per portion, a cache of the API's last answer (`cacheKcal`).
@MainActor
@Observable
final class MealShortcutsStore {

    private struct FileContents: Codable {
        var version = 3
        var dishes: [Dish]
        var pinned: [String]
        /// Absent in a version 1 file.
        var favourites: [FavouriteFood]?
    }

    private(set) var dishes: [Dish] = []
    private(set) var favourites = FavouritesState(pinned: [], favourites: [])

    private let fileURL: URL
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init(fileURL: URL? = nil) {
        if let fileURL {
            self.fileURL = fileURL
        } else {
            let directory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            self.fileURL = directory.appendingPathComponent("meal-shortcuts.json")
        }
        encoder.dateEncodingStrategy = .iso8601
        decoder.dateDecodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        load()
    }

    /// Dishes to offer, in Mes plats' order (`dishesInListOrder`): starred first, then the most used.
    var dishesByRelevance: [Dish] {
        dishesInListOrder(dishes) { isFavourite(Self.dishKey($0.id)) }
    }

    func dish(_ id: UUID) -> Dish? { dishes.first { $0.id == id } }

    /// The starred foods with their portions, in the order they were starred.
    var starredFoods: [FavouriteFood] { favourites.starredFoods }

    /// A new dish. `kcalTotal` is the whole dish's energy when the caller already has the API's answer for
    /// these foods (the add screen's total, a logged meal's per-food kcal): the list then shows it at once.
    @discardableResult
    func saveDish(name: String, servings: Int, items: [DishItem], kcalTotal: NutrientSum? = nil) -> Dish {
        let dish = Dish.new(name: name, servings: servings, items: items, now: Date(), kcalTotal: kcalTotal)
        dishes.append(dish)
        persist()
        return dish
    }

    func updateItems(of id: UUID, to items: [DishItem], kcalTotal: NutrientSum? = nil) {
        replace(id) { $0.withItems(items, now: Date(), kcalTotal: kcalTotal) }
    }

    func setServings(of id: UUID, to servings: Int) {
        replace(id) { $0.withServings(servings, now: Date()) }
    }

    func rename(_ id: UUID, to name: String) {
        replace(id) { $0.renamed(name, now: Date()) ?? $0 }
    }

    /// "Dupliquer": a copy named "<name> (copie)", starred if the original is.
    @discardableResult
    func duplicate(_ id: UUID, name: String) -> Dish? {
        guard let original = dish(id) else { return nil }
        let copy = original.duplicated(name: name, now: Date())
        dishes.append(copy)
        if isFavourite(Self.dishKey(id)) { favourites.pinned.append(Self.dishKey(copy.id)) }
        persist()
        return copy
    }

    func delete(_ id: UUID) {
        dishes.removeAll { $0.id == id }
        favourites.pinned.removeAll { $0 == Self.dishKey(id) }
        persist()
    }

    func markUsed(_ id: UUID) {
        replace(id) { $0.markedUsed(now: Date()) }
    }

    /// The API's answer for a dish, kept only while the dish still has the foods and servings it was asked
    /// for (`Dish.withKcal`). Writes only when the cached figure changes.
    func cacheKcal(of id: UUID, total: NutrientSum?, answeredItems: [DishItem], answeredServings: Int) {
        replace(id) { $0.withKcal(total: total, answeredItems: answeredItems, answeredServings: answeredServings) }
    }

    private func replace(_ id: UUID, _ change: (Dish) -> Dish) {
        guard let index = dishes.firstIndex(where: { $0.id == id }) else { return }
        let updated = change(dishes[index])
        guard updated != dishes[index] else { return }
        dishes[index] = updated
        persist()
    }

    // MARK: - Shared dish file (meal-logging step 7)

    /// Whether "Exporter mes plats" has anything to write: a dish with a food, or a starred food.
    var hasExportableContent: Bool {
        dishes.contains { !$0.items.isEmpty } || !favourites.starredFoods.isEmpty
    }

    /// Every dish and starred food as the shared file (`exportDishFile`): no nutrition, no portion.
    func exportFile(at date: Date = Date()) -> Data {
        encodeDishFile(exportDishFile(dishes: dishes, favourites: favourites, exportedAt: date))
    }

    /// The phone's dishes as the duplicate rule compares them.
    var dishesForImport: [DishFileDish] {
        dishes.map { DishFileDish($0, favourite: isFavourite(Self.dishKey($0.id))) }
    }

    /// "Importer N plats": the ticked dishes become new dishes and the file's favourites join the starred
    /// foods (`applyDishImport`). Their kcal per portion stay unknown until Mes plats asks the API.
    func importDishes(_ selected: [ImportedDish], favourites imported: [ImportedFavourite]) {
        let result = applyDishImport(
            dishes: selected, favourites: imported, to: dishes, favourites: favourites, now: Date())
        guard result.dishes != dishes || result.favourites != favourites else { return }
        dishes = result.dishes
        favourites = result.favourites
        persist()
    }

    func isFavourite(_ key: String) -> Bool { favourites.isStarred(key) }

    /// The ★ of a dish.
    func toggleFavourite(dish id: UUID) {
        let key = Self.dishKey(id)
        if favourites.isStarred(key) {
            favourites.pinned.removeAll { $0 == key }
        } else {
            favourites.pinned.append(key)
        }
        persist()
    }

    /// The ★ of a food: stars it with this portion, or unstars it.
    func toggleFavourite(_ food: FavouriteFood) {
        favourites = favourites.toggled(food)
        persist()
    }

    /// Gives the pins of a version 1 file the portion of the food's latest use (see the type's note). Run
    /// once the journal is loaded; writes only when something changed.
    func migrateFavourites(latestUses: [String: FavouriteFood]) {
        let migrated = favourites.migrated(latestUses: latestUses)
        guard migrated != favourites else { return }
        favourites = migrated
        persist()
    }

    nonisolated static func dishKey(_ id: UUID) -> String { dishFavouriteKey(id) }

    /// A recent food: the same ingredient cooked and weighed the same way.
    nonisolated static func foodKey(_ item: MealItem) -> String? {
        guard let ingredientId = item.ingredientId, !item.isQuickAdd else { return nil }
        return favouriteKey(ingredientId: ingredientId, cookingMethod: item.cookingMethod, measuredState: item.measuredState)
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL),
              let contents = try? decoder.decode(FileContents.self, from: data)
        else { return }
        dishes = contents.dishes
        favourites = FavouritesState(pinned: contents.pinned, favourites: contents.favourites ?? [])
    }

    private func persist() {
        let contents = FileContents(dishes: dishes, pinned: favourites.pinned, favourites: favourites.favourites)
        guard let data = try? encoder.encode(contents) else { return }
        try? data.write(to: fileURL, options: [.atomic, .completeFileProtectionUnlessOpen])
    }
}

/// A food eaten before, as the add screen's Récents tab offers it: the last way it was logged.
struct RecentFood: Identifiable, Hashable {
    let key: String
    let item: MealItem
    var id: String { key }
}

extension FavouriteFood {
    /// A food of a meal, starred with the portion it was logged with. Nil for a quick add.
    init?(item: MealItem) {
        guard let ingredientId = item.ingredientId, !item.isQuickAdd else { return nil }
        self.init(
            ingredientId: ingredientId, label: item.label, quantity: item.quantityG, unit: item.portion?.unit ?? "g",
            cookingMethod: item.cookingMethod, measuredState: item.measuredState, portion: item.portion)
    }

    /// The meal item it adds: its portion, never its nutrition.
    var mealItem: MealItem {
        MealItem(
            ingredientId: ingredientId, label: label, quantityG: quantity, cookingMethod: cookingMethod,
            measuredState: measuredState, portion: portion)
    }
}

extension JournalStore {
    /// Past foods ranked for [slot] (most eaten in that slot, then overall, then most recent), each with
    /// the quantity and cooking of its last use. Computed from the journal, never stored.
    func recentFoods(for slot: MealSlot, limit: Int) -> [RecentFood] {
        let index = foodUses()
        return rankRecents(index.uses, slot: slot, limit: limit).compactMap { index.recent($0) }
    }

    /// The add screen's Récents tab for [slot]: yesterday's foods in that slot first ("Hier au déjeuner"),
    /// then the usual ones ("Souvent au déjeuner").
    func recentSections(for slot: MealSlot, limit: Int, now: Date = Date()) -> (yesterday: [RecentFood], usually: [RecentFood]) {
        let index = foodUses()
        let sections = PocketNutritionCore.recentSections(index.uses, slot: slot, now: now, limit: limit)
        return (sections.yesterday.compactMap { index.recent($0) }, sections.usually.compactMap { index.recent($0) })
    }

    /// Each logged food's latest use as a favourite, for migrating the pins of a version 1 shortcuts file.
    func latestFoodUses() -> [String: FavouriteFood] {
        foodUses().latest.compactMapValues { FavouriteFood(item: $0.item) }
    }

    private struct FoodUses {
        var uses: [LoggedUse] = []
        var latest: [String: (at: Date, item: MealItem)] = [:]

        func recent(_ key: String) -> RecentFood? { latest[key].map { RecentFood(key: key, item: $0.item) } }
    }

    private func foodUses() -> FoodUses {
        var index = FoodUses()
        for meal in meals {
            // An item the server could not compute is not offered again as a recent food.
            for item in meal.items where item.isAvailable {
                guard let key = MealShortcutsStore.foodKey(item) else { continue }
                index.uses.append(LoggedUse(key: key, slot: meal.effectiveSlot, at: meal.savedAt.timeIntervalSince1970))
                if index.latest[key].map({ meal.savedAt > $0.at }) ?? true { index.latest[key] = (meal.savedAt, item) }
            }
        }
        return index
    }
}
