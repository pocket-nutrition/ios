// SPDX-License-Identifier: MPL-2.0

import Foundation

// The add screen's rules that are not filters (meal-logging topic 3, step 5): the Récents tab's two
// sections, the meal tray, and favourites. Android has the same rules with the same test cases
// (`AddScreen.kt`, `AddScreenTest`).

// MARK: - Récents

/// The Récents tab for a slot: yesterday's foods in that slot first ("Hier au déjeuner"), in the order they
/// were logged, then the usual ones ("Souvent au déjeuner") ranked by `rankRecents`, without the foods
/// already listed for yesterday.
public struct RecentSections: Equatable, Sendable {
    public let yesterday: [String]
    public let usually: [String]

    public init(yesterday: [String], usually: [String]) {
        self.yesterday = yesterday
        self.usually = usually
    }
}

/// `uses` are every logged food (key, slot, time). Yesterday is the calendar day before `now`'s, in
/// `calendar`'s time zone; `limit` caps the usual section only.
public func recentSections(
    _ uses: [LoggedUse], slot: MealSlot, now: Date, calendar: Calendar = .current, limit: Int
) -> RecentSections {
    let today = calendar.startOfDay(for: now)
    let yesterdayStart = calendar.date(byAdding: .day, value: -1, to: today) ?? today
    var seen: Set<String> = []
    let yesterday = uses
        .filter { use in
            let at = Date(timeIntervalSince1970: use.at)
            return use.slot == slot && at >= yesterdayStart && at < today
        }
        .sorted { $0.at < $1.at }
        .compactMap { seen.insert($0.key).inserted ? $0.key : nil }
    let usually = rankRecents(uses, slot: slot, limit: limit + yesterday.count)
        .filter { !seen.contains($0) }
        .prefix(max(0, limit))
    return RecentSections(yesterday: yesterday, usually: Array(usually))
}

// MARK: - The meal tray

/// The meal in progress, in a tray at the bottom of the add screen. Collapsed, it is a summary line, the
/// live total and "Enregistrer"; pulled up, it lists the meal's rows, at most one of them open (`OpenRow`).
public struct MealTray: Equatable, Sendable {
    public private(set) var isExpanded: Bool
    /// The open row's id, or nil when every row is closed.
    public private(set) var openRow: String?

    public init(isExpanded: Bool = false, openRow: String? = nil) {
        self.isExpanded = isExpanded
        self.openRow = openRow
    }

    /// The tray shows once the meal holds a row; an empty meal has nothing to total or save.
    public static func isShown(rowCount: Int) -> Bool { rowCount > 0 }

    /// Pulling the tray up (its handle, its summary). Only a meal with rows can be pulled up.
    public mutating func expand(rowCount: Int) {
        guard Self.isShown(rowCount: rowCount) else { return }
        isExpanded = true
    }

    /// "Réduire", or pushing the tray down: the rows hide, and the open one closes, keeping its values.
    public mutating func collapse() {
        isExpanded = false
        openRow = nil
    }

    /// A tap on a row's header: opens it, closing any other, or closes it.
    public mutating func tapRow(_ id: String) { openRow = OpenRow.toggle(openRow, tapped: id) }

    /// The open row's "OK".
    public mutating func confirmRow() { openRow = OpenRow.confirm(openRow) }

    /// The meal changed: a removed open row is closed, and an empty meal folds the tray away.
    public mutating func rowsChanged(_ ids: [String]) {
        if let openRow, !ids.contains(openRow) { self.openRow = nil }
        if ids.isEmpty { collapse() }
    }

    /// The search field took the focus: the person is looking for another food, so the open row closes
    /// and the tray goes down out of the way.
    public mutating func searchFocused() { collapse() }
}

/// Whether a search result is already in the meal: its "+" shows as a tick.
public func isInMeal(ingredientId: String, mealIngredientIds: [String]) -> Bool {
    mealIngredientIds.contains(ingredientId)
}

// MARK: - Favourites

/// A starred food with its portion (meal-logging decision 4): any catalogue food can be starred, and it is
/// stored with the portion it is added with, so the Favoris tab adds it in one tap and the shared dish file
/// can export it. Local only, like dishes. Never nutrition: its kcal come from the API when it is added.
public struct FavouriteFood: Codable, Hashable, Sendable {
    /// `food:<ingredientId>|<cookingMethod>|<measuredState>`, the key the ★ "Épingler" pins already used.
    public var key: String
    public var ingredientId: String
    public var label: String
    /// In `unit`: grams, or millilitres for a liquid.
    public var quantity: Double
    public var unit: String
    public var cookingMethod: String
    public var measuredState: String
    /// The row's portion ladder, as a saved meal item keeps it, so the food reopens as it was entered.
    public var portion: ItemPortion?

    public init(
        ingredientId: String, label: String, quantity: Double, unit: String, cookingMethod: String,
        measuredState: String, portion: ItemPortion? = nil
    ) {
        self.key = favouriteKey(ingredientId: ingredientId, cookingMethod: cookingMethod, measuredState: measuredState)
        self.ingredientId = ingredientId
        self.label = label
        self.quantity = quantity
        self.unit = unit
        self.cookingMethod = cookingMethod
        self.measuredState = measuredState
        self.portion = portion
    }
}

/// The key of a food favourite, the same one recents and the old pins use.
public func favouriteKey(ingredientId: String, cookingMethod: String, measuredState: String) -> String {
    "food:\(ingredientId)|\(cookingMethod)|\(measuredState)"
}

/// The favourites part of the shortcuts file. `pinned` keeps every star, dishes (`dish:<id>`) and foods
/// (`food:…`), as before; `favourites` adds each starred food's portion. Absent in files written before
/// favourites existed (version 1).
public struct FavouritesState: Codable, Equatable, Sendable {
    public var pinned: [String]
    public var favourites: [FavouriteFood]

    public init(pinned: [String], favourites: [FavouriteFood]) {
        self.pinned = pinned
        self.favourites = favourites
    }

    private enum CodingKeys: String, CodingKey { case pinned, favourites }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        pinned = try container.decodeIfPresent([String].self, forKey: .pinned) ?? []
        favourites = try container.decodeIfPresent([FavouriteFood].self, forKey: .favourites) ?? []
    }

    public func isStarred(_ key: String) -> Bool { pinned.contains(key) }

    /// The starred foods, in the order they were starred.
    public var starredFoods: [FavouriteFood] { favourites.filter { pinned.contains($0.key) } }

    /// The ★ of a food: stars it with this portion, or unstars it.
    public func toggled(_ food: FavouriteFood) -> FavouritesState {
        if isStarred(food.key) {
            return FavouritesState(
                pinned: pinned.filter { $0 != food.key }, favourites: favourites.filter { $0.key != food.key })
        }
        return FavouritesState(
            pinned: pinned + [food.key], favourites: favourites.filter { $0.key != food.key } + [food])
    }

    /// Pins made before favourites carried a portion ("Épingler" on a recent food) get the portion of the
    /// food's latest use in the journal, from `latestUses` (key → that use). A pin with no use left keeps
    /// its key, so the star is not lost, and gains a portion if the food is logged again and re-starred.
    /// Dish pins are left alone. Idempotent.
    public func migrated(latestUses: [String: FavouriteFood]) -> FavouritesState {
        let known = Set(favourites.map(\.key))
        let added = pinned
            .filter { $0.hasPrefix("food:") && !known.contains($0) }
            .compactMap { latestUses[$0] }
        return FavouritesState(pinned: pinned, favourites: favourites + added)
    }
}
