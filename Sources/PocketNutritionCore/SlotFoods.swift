// SPDX-License-Identifier: MPL-2.0

import Foundation

// One slot view: a slot of a day is one list of foods, whatever saved meal each food came from.
// These functions map what the person does to a food (add, edit, delete, undo) and the copy of yesterday's
// foods ("J'ai mangé la même chose qu'hier", "Comme hier midi", "Comme hier soir") back to the meal records the
// journal stores, without changing the record's shape (`MealRecordPayload` v2, per-food `macros` and the local
// `pending` mark optional). Android mirrors them in `model/SlotFoods.kt`, with the same test cases.
//
// Every food added is saved at once as its own record (part C), marked `pending` until `POST /nutrition`
// answers. Older meals may hold several foods: editing one of them splits it out into its own record,
// deleting one rewrites the meal, and a meal whose last food goes is deleted. A record whose figures changed
// is written `pending`, and the caller asks the server for it (now, or when the connection returns).

/// One food of a slot, with the meal record it lives in.
public struct SlotFood: Equatable, Sendable {
    public let mealId: String
    public let item: MealRecordPayload.Item
    /// Its record is `pending` and its own figures are not known yet: the row shows "calcul…" or "à calculer"
    /// instead of kcal, and the slot's total leaves it out.
    public let isAwaitingFigures: Bool

    public init(mealId: String, item: MealRecordPayload.Item, isAwaitingFigures: Bool = false) {
        self.mealId = mealId
        self.item = item
        self.isAwaitingFigures = isAwaitingFigures
    }
}

/// The slot a meal is filed under: its own, or (a meal saved before slots) the slot of its time.
public func recordSlot(_ meal: MealRecordPayload, calendar: Calendar = .current) -> MealSlot {
    meal.slot.flatMap(MealSlot.init(rawValue:))
        ?? mealSlot(for: Date(timeIntervalSince1970: meal.savedAt), calendar: calendar)
}

/// How many meals `meals` hold: one per local day and slot with at least one record. Since every food
/// is saved as its own record, the record count is a food count; an older record holding several foods is one meal.
public func journalMealCount(_ meals: [MealRecordPayload], calendar: Calendar = .current) -> Int {
    Set(meals.map { meal in
        "\(localDay(Date(timeIntervalSince1970: meal.savedAt), calendar: calendar)) \(recordSlot(meal, calendar: calendar).rawValue)"
    }).count
}

/// The foods of `slot` among one day's `meals`, as one list: meals oldest first (saving order on a tie),
/// each meal's foods in their order. There is no meal level on screen.
public func slotFoods(_ meals: [MealRecordPayload], slot: MealSlot, calendar: Calendar = .current) -> [SlotFood] {
    meals.enumerated()
        .filter { recordSlot($0.element, calendar: calendar) == slot }
        .sorted { ($0.element.savedAt, $0.offset) < ($1.element.savedAt, $1.offset) }
        .flatMap { entry in
            entry.element.items.map {
                SlotFood(mealId: entry.element.id, item: $0, isAwaitingFigures: isAwaitingFigures($0, in: entry.element))
            }
        }
}

/// Whether a food waits for the server: its record is `pending` and the food has no figures of its own.
public func isAwaitingFigures(_ item: MealRecordPayload.Item, in meal: MealRecordPayload) -> Bool {
    meal.isPending && foodFigures(item) == nil
}

/// Whether a slot (or a day) prints its "P 37 g · G 78 g · L 14 g" line: only when one of `foods` brings macros of
/// its own into the sums. A quick add's macros are unknown, a food awaiting its figures is left out of the sums,
/// and an unavailable food counts nothing: with only those, the line would print "P 0 g" as if it were known.
public func showsMacros(_ foods: [SlotFood]) -> Bool {
    foods.contains { !isQuickAdd($0.item) && $0.item.isAvailable && !$0.isAwaitingFigures }
}

/// The meal holding the food `itemId`, if any. Item ids are unique across the journal.
public func mealHolding(_ itemId: String, in meals: [MealRecordPayload]) -> MealRecordPayload? {
    meals.first { meal in meal.items.contains { $0.id == itemId } }
}

// MARK: - Figures

/// What a food knows of its own energy and macros: the server's figures, a quick add's typed energy only,
/// nothing for a food the server could not compute. Nil for a computed food saved without per-food
/// macros (a meal saved before them): its share of the meal is not known.
public func foodFigures(_ item: MealRecordPayload.Item) -> MealRecordPayload.Totals? {
    if !item.isAvailable { return .unknown }
    if item.ingredientId == nil, let energy = item.energyKcal {
        return .init(energyKcal: energy, proteinG: nil, carbohydratesG: nil, fatG: nil)
    }
    return item.macros
}

/// A meal's totals summed from its foods' own figures; nil when one food's share is not known.
public func figureTotals(_ items: [MealRecordPayload.Item]) -> MealRecordPayload.Totals? {
    var sum = MealRecordPayload.Totals.unknown
    for item in items {
        guard let figures = foodFigures(item) else { return nil }
        sum = sum + figures
    }
    return sum
}

/// A meal's energy and macros: from its foods' own figures, so that a quick add saved with zeros by an older
/// version still knows its energy only, else its saved totals.
public func recordTotals(_ meal: MealRecordPayload) -> MealRecordPayload.Totals {
    meal.items.isEmpty ? meal.totals : figureTotals(meal.items) ?? meal.totals
}

/// Whether a record has no figures yet ("calcul…", "à calculer"): it stays out of every sum until the server
/// answers. A record written by an older version holds zeros instead of unknowns.
public func isAwaitingFigures(_ meal: MealRecordPayload) -> Bool {
    meal.isPending && (meal.totals == .unknown || meal.totals == .zero)
}

/// Whether a food carries the note "Données incomplètes": the server answered, but its energy, protein, fat or
/// carbohydrate is unknown. Never a quick add, nor an unavailable food, which has its own text.
public func hasIncompleteFigures(_ item: MealRecordPayload.Item) -> Bool {
    guard item.isAvailable, !isQuickAdd(item), let macros = item.macros else { return false }
    return macros.isIncomplete
}

/// The server's answer for one food of a meal (`POST /nutrition`, per item).
public struct FoodAnswer: Equatable, Sendable {
    public var isAvailable: Bool
    public var macros: MealRecordPayload.Totals
    public var nutrients: NutrientTotals

    public init(isAvailable: Bool, macros: MealRecordPayload.Totals, nutrients: NutrientTotals) {
        self.isAvailable = isAvailable
        self.macros = macros
        self.nutrients = nutrients
    }
}

/// The foods of a meal the server is asked about: every one but quick adds, in order.
public func requestedFoods(_ meal: MealRecordPayload) -> [MealRecordPayload.Item] {
    meal.items.filter { !isQuickAdd($0) }
}

/// The meal with the server's answers written in: each food's macros (or `available: false`), the totals and
/// the nutrients summed over the countable foods, a quick add counting its typed energy, and the `pending`
/// mark cleared. `answers` are for `requestedFoods(meal)`, in order; nil when they do not line up.
public func answering(
    _ meal: MealRecordPayload, with answers: [FoodAnswer], updatedAt: Double
) -> MealRecordPayload? {
    guard answers.count == requestedFoods(meal).count else { return nil }
    var remaining = answers.makeIterator()
    var totals = MealRecordPayload.Totals.unknown
    var nutrients = NutrientTotals.empty
    var answered = meal
    answered.items = meal.items.map { item in
        var food = item
        if isQuickAdd(item) {
            let energy = item.energyKcal ?? 0
            totals = totals + .init(energyKcal: energy, proteinG: nil, carbohydratesG: nil, fatG: nil)
            nutrients = nutrients + NutrientTotals(["energyKcal": energy])
            return food
        }
        guard let answer = remaining.next() else { return food }
        if answer.isAvailable {
            food.available = nil
            food.macros = answer.macros
            totals = totals + answer.macros
            nutrients = nutrients + answer.nutrients
        } else {
            food.available = false
            food.macros = nil
        }
        return food
    }
    answered.totals = totals
    answered.nutrients = nutrients
    answered.updatedAt = updatedAt
    answered.pending = nil
    return answered
}

// MARK: - Changes

/// What one action does to the journal: meals to write (new or replaced) and meals to delete. The written
/// meals marked `pending` are the ones the caller asks the server about (`toCompute`).
public struct JournalPatch: Equatable, Sendable {
    public var upserts: [MealRecordPayload]
    public var deletes: [String]
    /// False when a meal's totals could not be worked out from its foods' figures (a meal saved before
    /// per-food macros): the caller must ask the server first and write only its answer.
    public var isExact: Bool

    public init(upserts: [MealRecordPayload] = [], deletes: [String] = [], isExact: Bool = true) {
        self.upserts = upserts
        self.deletes = deletes
        self.isExact = isExact
    }

    /// The meals written `pending`: their figures are to be asked from the server.
    public var toCompute: [String] { upserts.filter(\.isPending).map(\.id) }
}

// MARK: - Adding

/// Foods put into `slot` at once (a search result, a recent, a dish, a scan, a dictation): one record per
/// food, dated `savedAt` one second apart so they keep their order. A food to compute is written `pending`
/// with no figures; a quick add counts its typed energy at once. Item ids are kept; `newId` names the records.
public func addingFoods(
    _ items: [MealRecordPayload.Item], to slot: MealSlot, savedAt: Double, now: Double, newId: () -> String
) -> JournalPatch {
    let records = items.enumerated().map { index, item -> MealRecordPayload in
        if isQuickAdd(item) {
            let energy = item.energyKcal ?? 0
            return MealRecordPayload(
                id: newId(), savedAt: savedAt + Double(index), updatedAt: now, items: [item],
                totals: .init(energyKcal: energy, proteinG: nil, carbohydratesG: nil, fatG: nil), slot: slot.rawValue,
                nutrients: NutrientTotals(["energyKcal": energy]))
        }
        return MealRecordPayload(
            id: newId(), savedAt: savedAt + Double(index), updatedAt: now, items: [awaitingFigures(item)],
            totals: .unknown, slot: slot.rawValue, nutrients: nil, pending: true)
    }
    return JournalPatch(upserts: records)
}

// MARK: - Editing, deleting

/// A food's portion or cooking changed in its sheet. In a record of that one food, the record is rewritten
/// `pending`, the food without figures. In an older meal of several foods, the food is split out into its own
/// `pending` record `newMealId`, in the same slot and at the same time, and the meal goes on without it (as
/// `removingFood`). Nil when the food is not in the meal, or is a quick add (nothing to compute).
public func editingFood(
    _ item: MealRecordPayload.Item, in meal: MealRecordPayload, now: Double, newMealId: String,
    calendar: Calendar = .current
) -> JournalPatch? {
    guard meal.items.contains(where: { $0.id == item.id }), !isQuickAdd(item) else { return nil }
    let edited = awaitingFigures(item)
    if meal.items.count == 1 {
        var rewritten = meal
        rewritten.items = [edited]
        rewritten.totals = .unknown
        rewritten.nutrients = nil
        rewritten.updatedAt = now
        rewritten.pending = true
        return JournalPatch(upserts: [rewritten])
    }
    guard var patch = removingFood(item.id, from: meal, now: now) else { return nil }
    patch.upserts.append(MealRecordPayload(
        id: newMealId, savedAt: meal.savedAt, updatedAt: now, items: [edited], totals: .unknown,
        slot: recordSlot(meal, calendar: calendar).rawValue, nutrients: nil, pending: true))
    return patch
}

/// Deleting one food: the meal without it, or no meal at all when it was the last one. The meal's totals
/// are worked out from its foods' figures, or from the old totals less the deleted food's; it is written
/// `pending`, its nutrients to be asked again. Nil when the food is not in the meal.
public func removingFood(_ itemId: String, from meal: MealRecordPayload, now: Double) -> JournalPatch? {
    guard let removed = meal.items.first(where: { $0.id == itemId }) else { return nil }
    let rest = meal.items.filter { $0.id != itemId }
    guard !rest.isEmpty else { return JournalPatch(deletes: [meal.id]) }
    var kept = meal
    kept.items = rest
    kept.updatedAt = now
    kept.nutrients = nil
    kept.pending = true
    var isExact = true
    if let totals = figureTotals(rest) {
        kept.totals = totals
    } else if let share = foodFigures(removed) {
        kept.totals = meal.totals - share
    } else {
        isExact = false
    }
    return JournalPatch(upserts: [kept], isExact: isExact)
}

/// Undoing `patch`: the meals it rewrote or deleted put back as they were in `originals`, and the meals it
/// created deleted. Restored meals are dated `now`, so the vault takes them over the change it may already
/// hold; their foods and figures are exactly as before.
public func undoing(_ patch: JournalPatch, originals: [MealRecordPayload], now: Double) -> JournalPatch {
    let originalIds = Set(originals.map(\.id))
    let restored = originals.map { meal -> MealRecordPayload in
        var copy = meal
        copy.updatedAt = now
        return copy
    }
    let created = patch.upserts.map(\.id).filter { !originalIds.contains($0) }
    return JournalPatch(upserts: restored, deletes: created)
}

// MARK: - The same as yesterday

/// The slots of yesterday an empty slot of today offers to copy, in the order of their lines.
/// Déjeuner and Dîner offer yesterday's lunch and yesterday's dinner, since people eat the evening's leftovers
/// the next day at lunch; Petit-déjeuner and En-cas offer yesterday's same slot.
public func sameAsYesterdaySources(for slot: MealSlot) -> [MealSlot] {
    switch slot {
    case .lunch, .dinner: [.lunch, .dinner]
    case .breakfast, .snack: [slot]
    }
}

/// One line of an empty slot's offer: yesterday's meals of `source`, which one tap copies into today's slot.
public struct YesterdayOffer: Equatable, Sendable {
    public let source: MealSlot
    /// The line names its source ("Comme hier midi", "Comme hier soir") when the slot offers several; otherwise
    /// it reads "J'ai mangé la même chose qu'hier".
    public let namesSource: Bool
    /// Oldest first (saving order on a tie), never empty.
    public let meals: [MealRecordPayload]

    public init(source: MealSlot, namesSource: Bool, meals: [MealRecordPayload]) {
        self.source = source
        self.namesSource = namesSource
        self.meals = meals
    }
}

/// What an empty `slot` of today offers from yesterday (`sameAsYesterdaySources`): one line per source slot that
/// held at least one food yesterday. Empty once today's `slot` holds a meal, or when no source held a food.
public func sameAsYesterday(
    today: [MealRecordPayload], yesterday: [MealRecordPayload], slot: MealSlot, calendar: Calendar = .current
) -> [YesterdayOffer] {
    guard !today.contains(where: { recordSlot($0, calendar: calendar) == slot }) else { return [] }
    let sources = sameAsYesterdaySources(for: slot)
    return sources.compactMap { source in
        let meals = yesterday
            .enumerated()
            .filter { recordSlot($0.element, calendar: calendar) == source && !$0.element.items.isEmpty }
            .sorted { ($0.element.savedAt, $0.offset) < ($1.element.savedAt, $1.offset) }
            .map(\.element)
        return meals.isEmpty ? nil : YesterdayOffer(source: source, namesSource: sources.count > 1, meals: meals)
    }
}

/// Copies of `meals` filed under `slot`: new meal and food ids, the same foods and figures (no new
/// calculation), dated `savedAt` one second apart so they keep their order.
public func copyingMeals(
    _ meals: [MealRecordPayload], to slot: MealSlot, savedAt: Double, now: Double, newId: () -> String
) -> [MealRecordPayload] {
    meals.enumerated().map { index, meal in
        var copy = meal
        copy.id = newId()
        copy.items = meal.items.map { item in
            var food = item
            food.id = newId()
            return food
        }
        copy.savedAt = savedAt + Double(index)
        copy.updatedAt = now
        copy.slot = slot.rawValue
        return copy
    }
}

/// When a food put into `slot` on `day` is dated: now, when that is the day and the slot of the moment;
/// otherwise the slot's usual time on that day (`defaultMinutes`).
public func slotTime(for slot: MealSlot, on day: Date, now: Date, calendar: Calendar = .current) -> Date {
    if calendar.isDate(day, inSameDayAs: now), mealSlot(for: now, calendar: calendar) == slot { return now }
    return defaultDate(for: slot, on: day, calendar: calendar)
}

// MARK: - Helpers

private func isQuickAdd(_ item: MealRecordPayload.Item) -> Bool {
    item.ingredientId == nil && item.energyKcal != nil
}

/// A food whose figures are to be asked again: no macros, and not yet known to be unavailable.
private func awaitingFigures(_ item: MealRecordPayload.Item) -> MealRecordPayload.Item {
    var food = item
    food.macros = nil
    food.available = nil
    return food
}

extension MealRecordPayload.Totals {
    public static let zero = Self(energyKcal: 0, proteinG: 0, carbohydratesG: 0, fatG: 0)
    public static let unknown = Self(energyKcal: nil, proteinG: nil, carbohydratesG: nil, fatG: nil)

    public var isIncomplete: Bool { energyKcal == nil || proteinG == nil || carbohydratesG == nil || fatG == nil }

    /// Sum of the known values: a value is unknown only when unknown on both sides, as in `NutrientTotals`.
    public static func + (lhs: Self, rhs: Self) -> Self {
        func add(_ value: KeyPath<Self, Double?>) -> Double? {
            guard let a = lhs[keyPath: value], let b = rhs[keyPath: value] else { return lhs[keyPath: value] ?? rhs[keyPath: value] }
            return a + b
        }
        return Self(
            energyKcal: add(\.energyKcal), proteinG: add(\.proteinG), carbohydratesG: add(\.carbohydratesG), fatG: add(\.fatG))
    }

    /// Never below zero: a meal's figures, rounded when they were saved, can be a hair under one food's.
    public static func - (lhs: Self, rhs: Self) -> Self {
        func subtract(_ value: KeyPath<Self, Double?>) -> Double? {
            lhs[keyPath: value].map { max(0, $0 - (rhs[keyPath: value] ?? 0)) }
        }
        return Self(
            energyKcal: subtract(\.energyKcal), proteinG: subtract(\.proteinG),
            carbohydratesG: subtract(\.carbohydratesG), fatG: subtract(\.fatG))
    }
}
