// SPDX-License-Identifier: MPL-2.0

import Foundation
import Testing

import PocketNutritionCore

/// The add screen's Récents sections, meal tray and favourites. Android's `AddScreenTest` runs the same
/// cases.
@Suite("add screen")
struct AddScreenTests {

    // MARK: - Récents

    private static let paris: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Paris")!
        return calendar
    }()

    /// Seconds since the epoch of a local time in Paris on 2026-12-03 (`day` 0) or a day before.
    private static func at(day: Int, _ hour: Int, _ minute: Int = 0) -> Double {
        let components = DateComponents(year: 2026, month: 12, day: 3 + day, hour: hour, minute: minute)
        return paris.date(from: components)!.timeIntervalSince1970
    }

    private static let now = Date(timeIntervalSince1970: at(day: 0, 12, 40))

    @Test("yesterday's foods for the slot come first, in the order they were logged")
    func yesterdayFirst() {
        let uses = [
            LoggedUse(key: "food:rice|boiled|cooked", slot: .lunch, at: Self.at(day: -1, 12, 29)),
            LoggedUse(key: "food:salmon|roasted|cooked", slot: .lunch, at: Self.at(day: -1, 12, 30)),
            LoggedUse(key: "food:beans|steamed|cooked", slot: .lunch, at: Self.at(day: -1, 12, 31)),
            LoggedUse(key: "food:apple|raw|raw", slot: .snack, at: Self.at(day: -1, 16)),
            LoggedUse(key: "food:yogurt|raw|raw", slot: .lunch, at: Self.at(day: -3, 12)),
            LoggedUse(key: "food:yogurt|raw|raw", slot: .lunch, at: Self.at(day: -4, 12)),
        ]
        let sections = recentSections(uses, slot: .lunch, now: Self.now, calendar: Self.paris, limit: 8)
        #expect(sections.yesterday == ["food:rice|boiled|cooked", "food:salmon|roasted|cooked", "food:beans|steamed|cooked"])
        #expect(sections.usually == ["food:yogurt|raw|raw", "food:apple|raw|raw"])
    }

    @Test("a food eaten twice yesterday is listed once, and today's meals are not yesterday")
    func yesterdayDistinctAndBounded() {
        let uses = [
            LoggedUse(key: "food:bread|raw|raw", slot: .breakfast, at: Self.at(day: -1, 7)),
            LoggedUse(key: "food:bread|raw|raw", slot: .breakfast, at: Self.at(day: -1, 9)),
            LoggedUse(key: "food:tea|raw|raw", slot: .breakfast, at: Self.at(day: 0, 7)),
            LoggedUse(key: "food:jam|raw|raw", slot: .breakfast, at: Self.at(day: -2, 23, 59)),
        ]
        let sections = recentSections(uses, slot: .breakfast, now: Self.now, calendar: Self.paris, limit: 8)
        #expect(sections.yesterday == ["food:bread|raw|raw"])
        // Tea and jam each have one breakfast use; tea's is the more recent.
        #expect(sections.usually == ["food:tea|raw|raw", "food:jam|raw|raw"])
    }

    @Test("the limit caps the usual section, not yesterday's")
    func limitOnUsual() {
        let uses = (0..<5).map { LoggedUse(key: "food:f\($0)|raw|raw", slot: .dinner, at: Self.at(day: -1, 19, $0)) }
            + (5..<9).map { LoggedUse(key: "food:f\($0)|raw|raw", slot: .dinner, at: Self.at(day: -5, 19, $0)) }
        let sections = recentSections(uses, slot: .dinner, now: Self.now, calendar: Self.paris, limit: 2)
        #expect(sections.yesterday.count == 5)
        #expect(sections.usually == ["food:f8|raw|raw", "food:f7|raw|raw"])
    }

    @Test("no meal yesterday: only the usual section")
    func nothingYesterday() {
        let uses = [LoggedUse(key: "food:rice|boiled|cooked", slot: .lunch, at: Self.at(day: -2, 12))]
        let sections = recentSections(uses, slot: .lunch, now: Self.now, calendar: Self.paris, limit: 8)
        #expect(sections.yesterday.isEmpty)
        #expect(sections.usually == ["food:rice|boiled|cooked"])
    }

    // MARK: - Tray

    @Test("the tray shows only with a row, and an empty meal cannot be pulled up")
    func trayShown() {
        #expect(!MealTray.isShown(rowCount: 0))
        #expect(MealTray.isShown(rowCount: 1))
        var tray = MealTray()
        tray.expand(rowCount: 0)
        #expect(!tray.isExpanded)
        tray.expand(rowCount: 2)
        #expect(tray.isExpanded)
    }

    @Test("one row open at a time; OK and the header close it")
    func trayRows() {
        var tray = MealTray(isExpanded: true)
        tray.tapRow("rice")
        #expect(tray.openRow == "rice")
        tray.tapRow("salmon")
        #expect(tray.openRow == "salmon")
        tray.tapRow("salmon")
        #expect(tray.openRow == nil)
        tray.tapRow("rice")
        tray.confirmRow()
        #expect(tray.openRow == nil)
        #expect(tray.isExpanded)
    }

    @Test("collapsing closes the open row; so does focusing the search")
    func trayCollapse() {
        var tray = MealTray(isExpanded: true, openRow: "rice")
        tray.collapse()
        #expect(tray == MealTray())
        tray = MealTray(isExpanded: true, openRow: "rice")
        tray.searchFocused()
        #expect(tray == MealTray())
    }

    @Test("removing the open row closes it; emptying the meal folds the tray")
    func trayRowsChanged() {
        var tray = MealTray(isExpanded: true, openRow: "rice")
        tray.rowsChanged(["salmon", "rice"])
        #expect(tray.openRow == "rice")
        tray.rowsChanged(["salmon"])
        #expect(tray.openRow == nil)
        #expect(tray.isExpanded)
        tray.rowsChanged([])
        #expect(!tray.isExpanded)
    }

    @Test("a result already in the meal shows a tick")
    func resultTick() {
        #expect(isInMeal(ingredientId: "rice", mealIngredientIds: ["salmon", "rice"]))
        #expect(!isInMeal(ingredientId: "beans", mealIngredientIds: ["salmon", "rice"]))
    }

    // MARK: - Favourites

    private static let yogurt = FavouriteFood(
        ingredientId: "yogurt", label: "Yaourt nature", quantity: 125, unit: "g", cookingMethod: "raw",
        measuredState: "raw")
    private static let milk = FavouriteFood(
        ingredientId: "milk", label: "Lait demi-écrémé", quantity: 200, unit: "ml", cookingMethod: "raw",
        measuredState: "raw")

    @Test("a favourite's key is the pin key recents already use")
    func favouriteKeys() {
        #expect(Self.yogurt.key == "food:yogurt|raw|raw")
        #expect(favouriteKey(ingredientId: "rice", cookingMethod: "boiled", measuredState: "cooked") == "food:rice|boiled|cooked")
    }

    @Test("the star adds a food with its portion, at the end, and removes it")
    func toggleFavourite() {
        let dishKey = "dish:6f1c"
        var state = FavouritesState(pinned: [dishKey], favourites: [])
        state = state.toggled(Self.yogurt)
        state = state.toggled(Self.milk)
        #expect(state.pinned == [dishKey, "food:yogurt|raw|raw", "food:milk|raw|raw"])
        #expect(state.starredFoods == [Self.yogurt, Self.milk])
        #expect(state.starredFoods[1].unit == "ml")
        state = state.toggled(Self.yogurt)
        #expect(state.pinned == [dishKey, "food:milk|raw|raw"])
        #expect(state.starredFoods == [Self.milk])
        #expect(!state.isStarred("food:yogurt|raw|raw"))
    }

    @Test("old pins get the portion of the food's latest use; dish pins and lost foods keep their key")
    func migratePins() {
        let state = FavouritesState(pinned: ["dish:6f1c", "food:gone|raw|raw", "food:yogurt|raw|raw"], favourites: [])
        let migrated = state.migrated(latestUses: ["food:yogurt|raw|raw": Self.yogurt, "food:milk|raw|raw": Self.milk])
        #expect(migrated.pinned == state.pinned)
        #expect(migrated.favourites == [Self.yogurt])
        #expect(migrated.starredFoods == [Self.yogurt])
        #expect(migrated.migrated(latestUses: ["food:yogurt|raw|raw": Self.yogurt]) == migrated)
    }

    @Test("a version 1 shortcuts file reads with no favourite; version 2 round-trips")
    func favouritesFile() throws {
        let v1 = #"{"version":1,"dishes":[],"pinned":["food:yogurt|raw|raw","dish:6f1c"]}"#
        let old = try JSONDecoder().decode(FavouritesState.self, from: Data(v1.utf8))
        #expect(old.pinned == ["food:yogurt|raw|raw", "dish:6f1c"])
        #expect(old.favourites.isEmpty)

        let state = FavouritesState(pinned: ["food:milk|raw|raw"], favourites: [Self.milk])
        let data = try JSONEncoder().encode(state)
        #expect(try JSONDecoder().decode(FavouritesState.self, from: data) == state)
        let json = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        let favourite = try #require((json["favourites"] as? [[String: Any]])?.first)
        #expect(favourite["label"] as? String == "Lait demi-écrémé")
        #expect(VectorCorpus.double(favourite["quantity"]) == 200)
        #expect(favourite["unit"] as? String == "ml")
    }
}
