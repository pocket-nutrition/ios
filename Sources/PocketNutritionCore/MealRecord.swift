// SPDX-License-Identifier: MPL-2.0

import Foundation

/// A journal meal as it is stored in the vault: the plaintext of one `meal` record, before encryption.
///
/// Its own type rather than the app's `SavedMeal`, so the wire format cannot change by accident when the
/// UI model does, and so that another client (Android, the web viewer) can implement exactly this.
/// Timestamps are seconds since 1970 (a number, not a date string) so no client has to agree on a
/// date format. Readers ignore fields they do not know.
///
/// Version 2 (2026-11) adds three optional fields: the meal's `slot` (breakfast, lunch, dinner, snack),
/// the full `nutrients` the engine returned, and `energy_kcal` on an item typed as a bare calorie figure
/// ("quick add", no ingredient). A v1 record still decodes, with those fields absent. A v1-only client
/// refuses a v2 record as `unsupportedVersion`, and the sync never overwrites what it cannot read.
///
/// Per-food `macros` (2026-12, meal-logging step 4) is one optional item field: the item's energy and
/// three macros as `POST /nutrition` answered them when the meal was saved, so the Journal can show each
/// food's kcal. Additive, like `portion`: it does not change `version`, and an older reader ignores it, so
/// a phone not yet updated still shows every meal. Items saved without it show no kcal (never recomputed).
/// Briefly, the apps wrote such records as version 3; v3 is still read, as v2 with macros, and
/// written back as v2. The same JSON is read and written by Android and read by the web viewer;
/// `Tests/PocketNutritionCoreTests/Fixtures/meal-record-macros.json` is the shared fixture.
public struct MealRecordPayload: Codable, Equatable, Sendable {

    /// Written by this client.
    public static let version = 2
    /// Read by this client: v3 is the same format, written briefly before per-food `macros` went back to v2.
    public static let readableVersions: ClosedRange<Int> = 1...3

    public struct Item: Codable, Equatable, Sendable {
        public var id: String
        public var ingredientId: String?
        public var label: String
        public var quantityG: Double
        public var cookingMethod: String
        public var measuredState: String
        /// v2: set only on a quick-add item (no ingredient, an energy figure typed by the person).
        public var energyKcal: Double?
        /// Written only as `false`: the server could not compute the item, so its nutrients are unknown
        /// and the meal's totals leave it out. Absent means available, which is how every record written
        /// before the field existed reads. Additive, so it does not change `version`: an older reader
        /// ignores it and still shows totals that already exclude the item.
        public var available: Bool?
        /// How the builder row was entered (unit, portion, serving unit, yield factors), so the meal reopens as
        /// it was entered. Absent in records written before it existed and on quick-add items. Additive, like
        /// `available`: it does not change `version`, and an older reader ignores it.
        public var portion: ItemPortion?
        /// The item's own energy and macros from the API's answer for the meal. Absent on items saved before
        /// it existed, on a quick-add item (its energy is `energyKcal`) and on an unavailable item. Additive,
        /// like `portion`: it does not change `version`, and an older reader ignores it.
        public var macros: Totals?

        /// `available` absent counts as true.
        public var isAvailable: Bool { available ?? true }

        public init(
            id: String, ingredientId: String?, label: String, quantityG: Double, cookingMethod: String,
            measuredState: String, energyKcal: Double? = nil, available: Bool? = nil, portion: ItemPortion? = nil,
            macros: Totals? = nil
        ) {
            self.id = id
            self.ingredientId = ingredientId
            self.label = label
            self.quantityG = quantityG
            self.cookingMethod = cookingMethod
            self.measuredState = measuredState
            self.energyKcal = energyKcal
            self.available = available
            self.portion = portion
            self.macros = macros
        }

        private enum CodingKeys: String, CodingKey {
            case id, label, available, portion, macros
            case ingredientId = "ingredient_id"
            case quantityG = "quantity_g"
            case cookingMethod = "cooking_method"
            case measuredState = "measured_state"
            case energyKcal = "energy_kcal"
        }
    }

    /// Energy and macros. Nil is unknown, never 0, and is written as `null` so that no reader mistakes it for
    /// an omission; a missing key reads as nil too. Records saved before 2026-12 hold 0 for an unknown value.
    public struct Totals: Codable, Equatable, Sendable {
        public var energyKcal: Double?
        public var proteinG: Double?
        public var carbohydratesG: Double?
        public var fatG: Double?

        public init(energyKcal: Double?, proteinG: Double?, carbohydratesG: Double?, fatG: Double?) {
            self.energyKcal = energyKcal
            self.proteinG = proteinG
            self.carbohydratesG = carbohydratesG
            self.fatG = fatG
        }

        private enum CodingKeys: String, CodingKey {
            case energyKcal = "energy_kcal"
            case proteinG = "protein_g"
            case carbohydratesG = "carbohydrates_g"
            case fatG = "fat_g"
        }

        public func encode(to encoder: any Encoder) throws {
            var c = encoder.container(keyedBy: CodingKeys.self)
            try c.encode(energyKcal, forKey: .energyKcal)
            try c.encode(proteinG, forKey: .proteinG)
            try c.encode(carbohydratesG, forKey: .carbohydratesG)
            try c.encode(fatG, forKey: .fatG)
        }
    }

    public var version: Int
    /// The meal's id, which is also the vault record id. Lowercase UUID.
    public var id: String
    public var savedAt: Double
    /// Last edit; the newer side wins when two devices edited the same meal.
    public var updatedAt: Double
    public var items: [Item]
    public var totals: Totals
    /// v2: `breakfast`, `lunch`, `dinner` or `snack`. Absent in v1; readers then derive it from `saved_at`.
    public var slot: String?
    /// v2: every nutrient the engine returned for the meal, keyed by API field name. Absent in v1.
    public var nutrients: NutrientTotals?
    /// Written only as `true`: the record's figures are still to be asked from `POST /nutrition` (a food just
    /// added or edited, offline or while the server answers; a meal a food left, whose nutrients changed).
    /// Local: the vault sync holds such a record back until it is computed, so it never
    /// reaches another device. Additive, like the item fields: an older reader ignores it.
    public var pending: Bool?

    /// `pending` absent counts as false.
    public var isPending: Bool { pending == true }

    public init(
        id: String, savedAt: Double, updatedAt: Double, items: [Item], totals: Totals,
        slot: String? = nil, nutrients: NutrientTotals? = nil, pending: Bool? = nil
    ) {
        self.version = Self.version
        self.id = id
        self.savedAt = savedAt
        self.updatedAt = updatedAt
        self.items = items
        self.totals = totals
        self.slot = slot
        self.nutrients = nutrients
        self.pending = pending
    }

    private enum CodingKeys: String, CodingKey {
        case version = "v"
        case id, items, totals, slot, nutrients, pending
        case savedAt = "saved_at"
        case updatedAt = "updated_at"
    }
}

public enum MealRecordError: Error, Equatable, Sendable {
    case malformed
    /// Written by a newer version of the app: leave it alone rather than overwrite what cannot be read.
    case unsupportedVersion(Int)
    /// The payload names another meal than the record it arrived in: a swapped record.
    case idMismatch
}

/// Always written at the current `version`, whatever version the payload was read at: a meal read from a
/// v3 record and written back becomes v2, its per-food macros kept.
public func encodeMealRecord(_ meal: MealRecordPayload) throws -> Data {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys]
    var current = meal
    current.version = MealRecordPayload.version
    return try encoder.encode(current)
}

public func decodeMealRecord(_ plaintext: Data, expectedId: String) throws(MealRecordError) -> MealRecordPayload {
    let meal: MealRecordPayload
    do { meal = try JSONDecoder().decode(MealRecordPayload.self, from: plaintext) } catch { throw .malformed }
    guard MealRecordPayload.readableVersions.contains(meal.version) else { throw .unsupportedVersion(meal.version) }
    guard meal.id == expectedId else { throw .idMismatch }
    return meal
}
