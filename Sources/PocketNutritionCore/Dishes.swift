// SPDX-License-Identifier: MPL-2.0

import Foundation

// Mes plats (meal-logging topic 4, step 6): the dishes saved on this phone, their foods, and the rules the
// tab, the detail editor and the add screen's dish mode share. Local only (decision 6); the shared dish
// file (step 7) moves them between phones. Android's `Dishes.kt` holds the same rules, tested with the
// same cases (`DishesTest`).

/// One food of a dish: what it is, how much of it, and how it is cooked and weighed. Never its nutrition:
/// a dish's kcal come from `POST /nutrition` (see `Dish.kcalPerPortion`).
public struct DishItem: Codable, Hashable, Sendable, Identifiable {
    public var id: UUID
    public var ingredientId: String?
    public var label: String
    /// In `unit`. Stored as `quantityG`, the key dishes have always used (they were meal items).
    public var quantity: Double
    /// "g" or "ml", on the item itself since shortcuts file version 3. Before, the unit lived only inside
    /// `portion`, and a food without a portion was sent as grams, so 200 ml of milk came back as 200 g
    /// (the gap step 7a found). An older item reads it from its portion, else grams (`dishItemUnit`).
    public var unit: String
    public var cookingMethod: String
    public var measuredState: String
    /// The row's portion ladder, cached API data, so the food reopens as it was entered. Absent on a food
    /// that never went through the add screen (an imported one).
    public var portion: ItemPortion?
    /// "À vérifier" on the dish's screen: a food imported from a dish file whose id the catalogue no longer
    /// knows (found again by its name, or kept by its id alone). Stays until the food is replaced or removed.
    /// Written only when true.
    public var toCheck: Bool

    public init(
        id: UUID = UUID(), ingredientId: String?, label: String, quantity: Double, unit: String,
        cookingMethod: String, measuredState: String, portion: ItemPortion? = nil, toCheck: Bool = false
    ) {
        self.id = id
        self.ingredientId = ingredientId
        self.label = label
        self.quantity = quantity
        self.unit = dishItemUnit(stored: unit, portionUnit: portion?.unit)
        self.cookingMethod = cookingMethod
        self.measuredState = measuredState
        self.portion = portion
        self.toCheck = toCheck
    }

    private enum CodingKeys: String, CodingKey {
        case id, ingredientId, label, unit, cookingMethod, measuredState, portion, toCheck
        case quantity = "quantityG"
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encodeIfPresent(ingredientId, forKey: .ingredientId)
        try c.encode(label, forKey: .label)
        try c.encode(quantity, forKey: .quantity)
        try c.encode(unit, forKey: .unit)
        try c.encode(cookingMethod, forKey: .cookingMethod)
        try c.encode(measuredState, forKey: .measuredState)
        try c.encodeIfPresent(portion, forKey: .portion)
        if toCheck { try c.encode(true, forKey: .toCheck) }
    }

    /// Reads every dish written so far: version 1 and 2 items are meal items (`quantityG`, no `unit`, and
    /// fields a dish ignores such as `macros`), and get their unit from `dishItemUnit`.
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        ingredientId = try c.decodeIfPresent(String.self, forKey: .ingredientId)
        label = try c.decode(String.self, forKey: .label)
        quantity = try c.decode(Double.self, forKey: .quantity)
        cookingMethod = try c.decode(String.self, forKey: .cookingMethod)
        measuredState = try c.decode(String.self, forKey: .measuredState)
        portion = try c.decodeIfPresent(ItemPortion.self, forKey: .portion)
        unit = dishItemUnit(stored: try c.decodeIfPresent(String.self, forKey: .unit), portionUnit: portion?.unit)
        toCheck = try c.decodeIfPresent(Bool.self, forKey: .toCheck) ?? false
    }

    /// The add screen's row for this food, in its own unit: with its portion as it was entered, else the
    /// quantity as a single portion.
    public func row(id rowId: String) -> MealIngredient {
        var row = savedItemRow(
            id: rowId, label: label, ingredientId: ingredientId ?? rowId, cookingMethod: cookingMethod,
            quantity: quantity, measuredState: measuredState, portion: portion, unit: unit)
        row.unit = unit
        return row
    }

    /// The same food, `parts` portions of a dish made for `servings` (`scale-dish-quantity`).
    public func scaled(servings: Int, parts: Double) -> DishItem {
        var copy = self
        copy.quantity = scaleDishQuantity(quantity, servings: Double(servings), parts: parts)
        return copy
    }
}

/// The unit of a dish food: its own when stored, else its portion's (a version 1 or 2 file), else grams.
/// Anything but "ml" reads as grams, the unit every older item was sent in.
public func dishItemUnit(stored: String?, portionUnit: String?) -> String {
    (stored ?? portionUnit ?? "g").lowercased() == "ml" ? "ml" : "g"
}

/// A dish: its foods and quantities for `servings` portions (a gratin for 4 is saved once, eaten a quarter
/// at a time).
public struct Dish: Codable, Hashable, Sendable, Identifiable {
    public var id: UUID
    public var name: String
    public var servings: Int
    public var items: [DishItem]
    public var createdAt: Date
    public var updatedAt: Date
    public var lastUsedAt: Date?
    public var useCount: Int
    /// The kcal of one portion, from the API's last answer for these foods: a cache of an API result, like
    /// a saved meal's totals, never embedded data and never exported. Nil until known (shown "—"), cleared
    /// when the foods change, rescaled when the servings change.
    public var kcalPerPortion: Double?
    /// The answer had a food with no known energy: `kcalPerPortion` is only a minimum. Written only when true.
    public var kcalIsMinimum: Bool

    /// One portion's kcal as a sum: unknown, exact or a minimum.
    public var portionKcal: NutrientSum { NutrientSum(total: kcalPerPortion, minimum: kcalIsMinimum) }

    public init(
        id: UUID = UUID(), name: String, servings: Int, items: [DishItem], createdAt: Date, updatedAt: Date,
        lastUsedAt: Date? = nil, useCount: Int = 0, kcalPerPortion: Double? = nil,
        kcalIsMinimum: Bool = false
    ) {
        self.id = id
        self.name = name
        self.servings = servings
        self.items = items
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.lastUsedAt = lastUsedAt
        self.useCount = useCount
        self.kcalPerPortion = kcalPerPortion
        self.kcalIsMinimum = kcalIsMinimum
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, servings, items, createdAt, updatedAt, lastUsedAt, useCount, kcalPerPortion, kcalIsMinimum
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(name, forKey: .name)
        try c.encode(servings, forKey: .servings)
        try c.encode(items, forKey: .items)
        try c.encode(createdAt, forKey: .createdAt)
        try c.encode(updatedAt, forKey: .updatedAt)
        try c.encodeIfPresent(lastUsedAt, forKey: .lastUsedAt)
        try c.encode(useCount, forKey: .useCount)
        try c.encodeIfPresent(kcalPerPortion, forKey: .kcalPerPortion)
        if kcalIsMinimum { try c.encode(true, forKey: .kcalIsMinimum) }
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        servings = max(1, try c.decodeIfPresent(Int.self, forKey: .servings) ?? 1)
        items = try c.decodeIfPresent([DishItem].self, forKey: .items) ?? []
        createdAt = try c.decode(Date.self, forKey: .createdAt)
        updatedAt = try c.decodeIfPresent(Date.self, forKey: .updatedAt) ?? createdAt
        lastUsedAt = try c.decodeIfPresent(Date.self, forKey: .lastUsedAt)
        useCount = try c.decodeIfPresent(Int.self, forKey: .useCount) ?? 0
        kcalPerPortion = try c.decodeIfPresent(Double.self, forKey: .kcalPerPortion)
        kcalIsMinimum = try c.decodeIfPresent(Bool.self, forKey: .kcalIsMinimum) ?? false
    }

    /// A new dish from the add screen's rows (dish mode, or "Enregistrer comme plat"): the name trimmed, at
    /// least one portion, and the kcal per portion when the screen already has the API's answer.
    public static func new(
        name: String, servings: Int, items: [DishItem], now: Date, kcalTotal: NutrientSum? = nil
    ) -> Dish {
        let portions = max(1, servings)
        return Dish(
            name: name.trimmingCharacters(in: .whitespacesAndNewlines), servings: portions, items: items,
            createdAt: now, updatedAt: now
        ).withPortionKcal(ofTotal: kcalTotal, servings: portions)
    }

    /// Other foods: the cached kcal no longer describe them, unless the caller has the API's answer for the
    /// new foods (`kcalTotal`, the whole dish).
    public func withItems(_ incoming: [DishItem], now: Date, kcalTotal: NutrientSum? = nil) -> Dish {
        // The add screen's rows carry no "À vérifier": a food still the same one keeps its flag.
        let newItems = incoming.map { item -> DishItem in
            guard let old = items.first(where: { $0.id == item.id }), old.toCheck,
                  old.ingredientId == item.ingredientId, old.label == item.label
            else { return item }
            var kept = item
            kept.toCheck = true
            return kept
        }
        var copy = self
        copy.items = newItems
        copy.updatedAt = now
        if newItems != items || kcalTotal != nil {
            copy = copy.withPortionKcal(ofTotal: kcalTotal, servings: servings)
        }
        return copy
    }

    /// The same foods for another number of portions: one portion is a different share of the same total,
    /// so the cached kcal are rescaled rather than asked again.
    public func withServings(_ count: Int, now: Date) -> Dish {
        let portions = max(1, count)
        guard portions != servings else { return self }
        var copy = self
        copy.servings = portions
        copy.updatedAt = now
        copy.kcalPerPortion = kcalPerPortion.map { $0 * Double(servings) / Double(portions) }
        return copy
    }

    /// Nil when the trimmed name is empty: a dish always has a name.
    public func renamed(_ newName: String, now: Date) -> Dish? {
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        var copy = self
        copy.name = trimmed
        copy.updatedAt = now
        return copy
    }

    /// "Dupliquer": a new dish with the same foods (new ids), never used yet.
    public func duplicated(name newName: String, now: Date) -> Dish {
        Dish(
            name: newName, servings: servings, items: items.map { var item = $0; item.id = UUID(); return item },
            createdAt: now, updatedAt: now, kcalPerPortion: kcalPerPortion, kcalIsMinimum: kcalIsMinimum)
    }

    public func markedUsed(now: Date) -> Dish {
        var copy = self
        copy.lastUsedAt = now
        copy.useCount += 1
        return copy
    }

    /// The API's answer for `answeredItems` at `answeredServings`, kept only if the dish still has those
    /// foods and portions: an answer that lands after an edit describes a dish that no longer exists.
    public func withKcal(total: NutrientSum?, answeredItems: [DishItem], answeredServings: Int) -> Dish {
        guard answeredItems == items, answeredServings == servings else { return self }
        return withPortionKcal(ofTotal: total, servings: servings)
    }

    private func withPortionKcal(ofTotal total: NutrientSum?, servings: Int) -> Dish {
        var copy = self
        copy.kcalPerPortion = total?.total.map { $0 / Double(servings) }
        copy.kcalIsMinimum = total?.minimum ?? false
        return copy
    }

    /// `parts` portions of the dish, as meal items: what "+" in the add screen and "Ajouter au dîner" add.
    public func portion(parts: Double = 1) -> [DishItem] {
        items.map { $0.scaled(servings: servings, parts: parts) }
    }
}

/// A dish's whole kcal from the API's per-food answer (`nutrientSum`; nil entries are foods with no known
/// energy). Nil when none is known.
public func dishKcalTotal(itemKcal: [Double?]) -> NutrientSum? {
    let sum = nutrientSum(itemKcal)
    return itemKcal.isEmpty || sum.total == nil ? nil : sum
}

/// Mes plats' order, which the add screen's Mes plats tab and pill share: starred dishes first, then the
/// most used, then the most recently used (or created), then by name.
public func dishesInListOrder(_ dishes: [Dish], isStarred: (Dish) -> Bool) -> [Dish] {
    dishes.sorted { a, b in
        let sa = isStarred(a), sb = isStarred(b)
        if sa != sb { return sa }
        if a.useCount != b.useCount { return a.useCount > b.useCount }
        let ra = a.lastUsedAt ?? a.createdAt, rb = b.lastUsedAt ?? b.createdAt
        if ra != rb { return ra > rb }
        return a.name.localizedStandardCompare(b.name) == .orderedAscending
    }
}

/// When a dish added from its detail ("Ajouter au dîner · 19:30") is eaten: now in the slot of the current
/// time, else today at the chosen slot's usual time, as the add screen does for a slot's "+".
public func dishMealDate(slot: MealSlot, now: Date, calendar: Calendar = .current) -> Date {
    mealSlot(for: now, calendar: calendar) == slot ? now : defaultDate(for: slot, on: now, calendar: calendar)
}

/// What the add screen composes: a meal for a slot, or a dish (meal-logging step 6, "dish mode"). In dish
/// mode the tray's button reads "Enregistrer le plat"; a new dish then asks for its name and servings, an
/// existing one takes the new foods.
public enum AddScreenMode: Equatable, Sendable {
    case meal
    /// `nil` for "Nouveau plat", else the dish whose foods are being edited.
    case dish(UUID?)

    public var isDish: Bool { self != .meal }

    /// Saving asks for a name and servings: a new dish only.
    public var asksForName: Bool { self == .dish(nil) }

    /// The tiles that make sense: a dish is foods and portions, so only the barcode adds to it. Photo and
    /// dictation file a meal capture in the journal, which a dish has no place for.
    public var showsCaptureTiles: Bool { self == .meal }
}

extension MealIngredient {
    /// The catalogue id to send and to save, nil for a food known only by its name. A row built from a
    /// saved food without an id carries its own row id in `ingredientId` (`DishItem.row`,
    /// `MealItem.asMealIngredient`); sending that as an id would make the API look for a food that does
    /// not exist instead of reading the name.
    public var catalogueId: String? { ingredientId == id || ingredientId.isEmpty ? nil : ingredientId }

    /// The row at `quantity`, as one portion of that weight: how a dish's food is resized to the portion
    /// eaten, its ladder restarting from there. `quantity` is in the state the row is weighed in, and the
    /// base portion is always a raw weight, so a cooked weight is divided by its yield.
    public func resized(to quantity: Double) -> MealIngredient {
        var copy = self
        copy.quantity = quantity
        copy.basePortionG = measuredState == "cooked"
            ? quantity / resolveYieldFactor(yieldFactors, method: cookingMethod)
            : quantity
        copy.portionFactor = 1
        copy.unitCount = 1
        return copy
    }
}
