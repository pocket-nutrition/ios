// SPDX-License-Identifier: MPL-2.0

/// What a meal builder row needs to reopen as it was entered: its unit, its place on the portion ladder
/// (base portion, factor, serving unit and count), and the yield factors that convert its weight when its
/// cooking method changes. Saved on each item of a journal meal, so editing the meal later shows "2 filets"
/// rather than "1 portion" and still converts the weight (website#133).
///
/// Every value here came from the API when the row was built; the app stores it with the meal, as it
/// stores the meal's nutrients, and never makes one up. Optional on the item: a meal saved before the field
/// existed reopens as before, its weight as a single portion with nothing to convert with.
///
/// The JSON is the same in the local journal file and in the vault `meal` record (snake_case, the record's
/// style), and the same on iOS and Android. Additive, so the record's `v` does not change: an older reader
/// ignores the field.
public struct ItemPortion: Codable, Hashable, Sendable {

    /// A serving unit as the record stores it: `ServingUnit` in snake_case.
    public struct Unit: Codable, Hashable, Sendable {
        public struct Label: Codable, Hashable, Sendable {
            public var lang: String
            public var text: String

            public init(lang: String, text: String) {
                self.lang = lang
                self.text = text
            }
        }

        public var unit: String
        public var labels: [Label]
        public var volumeMl: Double
        public var grams: Double

        public init(unit: String, labels: [Label], volumeMl: Double, grams: Double) {
            self.unit = unit
            self.labels = labels
            self.volumeMl = volumeMl
            self.grams = grams
        }

        init(_ unit: ServingUnit) {
            self.init(
                unit: unit.unit, labels: unit.labels.map { Label(lang: $0.lang, text: $0.text) },
                volumeMl: unit.volumeMl, grams: unit.grams)
        }

        var servingUnit: ServingUnit {
            ServingUnit(
                unit: unit, labels: labels.map { LocalizedText(lang: $0.lang, text: $0.text) }, volumeMl: volumeMl,
                grams: grams)
        }

        private enum CodingKeys: String, CodingKey {
            case unit, labels, grams
            case volumeMl = "volume_ml"
        }
    }

    /// The row's quantity unit: "g" or "ml". The item's `quantity_g` holds the quantity in this unit.
    public var unit: String
    public var displayUnit: String
    public var basePortionG: Double
    public var portionFactor: Double
    public var unitCount: Double
    /// The `unit` key of the serving unit picked on the ladder, one of `servingUnits`; absent when none.
    public var selectedUnit: String?
    public var servingUnits: [Unit]
    public var servingMode: String?
    public var yieldFactors: [String: Double]
    public var canEatRaw: Bool?
    /// Written only as `true`: an Open Food Facts product, locked to raw.
    public var industrial: Bool?
    public var imageUrl: String?

    public init(
        unit: String, displayUnit: String, basePortionG: Double, portionFactor: Double, unitCount: Double,
        selectedUnit: String?, servingUnits: [Unit], servingMode: String?, yieldFactors: [String: Double],
        canEatRaw: Bool?, industrial: Bool?, imageUrl: String?
    ) {
        self.unit = unit
        self.displayUnit = displayUnit
        self.basePortionG = basePortionG
        self.portionFactor = portionFactor
        self.unitCount = unitCount
        self.selectedUnit = selectedUnit
        self.servingUnits = servingUnits
        self.servingMode = servingMode
        self.yieldFactors = yieldFactors
        self.canEatRaw = canEatRaw
        self.industrial = industrial
        self.imageUrl = imageUrl
    }

    private enum CodingKeys: String, CodingKey {
        case unit, industrial
        case displayUnit = "display_unit"
        case basePortionG = "base_portion_g"
        case portionFactor = "portion_factor"
        case unitCount = "unit_count"
        case selectedUnit = "selected_unit"
        case servingUnits = "serving_units"
        case servingMode = "serving_mode"
        case yieldFactors = "yield_factors"
        case canEatRaw = "can_eat_raw"
        case imageUrl = "image_url"
    }

    /// Hand-written so an empty list or map may be left out, as Android's local journal file does: the
    /// synthesized decoder would throw `keyNotFound` for `serving_units` or `yield_factors`.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        unit = try c.decode(String.self, forKey: .unit)
        displayUnit = try c.decode(String.self, forKey: .displayUnit)
        basePortionG = try c.decode(Double.self, forKey: .basePortionG)
        portionFactor = try c.decode(Double.self, forKey: .portionFactor)
        unitCount = try c.decode(Double.self, forKey: .unitCount)
        selectedUnit = try c.decodeIfPresent(String.self, forKey: .selectedUnit)
        servingUnits = try c.decodeIfPresent([Unit].self, forKey: .servingUnits) ?? []
        servingMode = try c.decodeIfPresent(String.self, forKey: .servingMode)
        yieldFactors = try c.decodeIfPresent([String: Double].self, forKey: .yieldFactors) ?? [:]
        canEatRaw = try c.decodeIfPresent(Bool.self, forKey: .canEatRaw)
        industrial = try c.decodeIfPresent(Bool.self, forKey: .industrial)
        imageUrl = try c.decodeIfPresent(String.self, forKey: .imageUrl)
    }

    /// A builder row's portion, to save with its item.
    public init(row: MealIngredient) {
        self.init(
            unit: row.unit, displayUnit: row.displayUnit, basePortionG: row.basePortionG,
            portionFactor: row.portionFactor, unitCount: row.unitCount, selectedUnit: row.selectedUnit?.unit,
            servingUnits: row.servingUnits.map(Unit.init), servingMode: row.servingMode,
            yieldFactors: row.yieldFactors, canEatRaw: row.canEatRaw,
            industrial: row.isIndustrialProduct ? true : nil, imageUrl: row.imageUrl)
    }

    /// The builder row a saved item reopens as: its own method, weighed state and quantity, on this portion.
    public func row(
        id: String, label: String, ingredientId: String, cookingMethod: String, quantity: Double,
        measuredState: String
    ) -> MealIngredient {
        let units = servingUnits.map(\.servingUnit)
        return MealIngredient(
            id: id, label: label, ingredientId: ingredientId, cookingMethod: cookingMethod, quantity: quantity,
            unit: unit, measuredState: measuredState, basePortionG: basePortionG, portionFactor: portionFactor,
            servingUnits: units, selectedUnit: selectedUnit.flatMap { key in units.first { $0.unit == key } },
            unitCount: unitCount, displayUnit: displayUnit, canEatRaw: canEatRaw, yieldFactors: yieldFactors,
            imageUrl: imageUrl, servingMode: servingMode, isIndustrialProduct: industrial ?? false)
    }
}

/// The builder row a saved item reopens as. With its `portion`, exactly as it was entered. Without one (a
/// meal saved before the field existed), the saved weight becomes a single portion in grams with no serving
/// unit and no yield factor, so a method change cannot convert it: the old behaviour, kept for old meals.
/// `unit` is that single portion's unit: grams for a meal item, the food's own unit for a dish food (an
/// imported `ml` food has no portion and must stay in millilitres).
public func savedItemRow(
    id: String, label: String, ingredientId: String, cookingMethod: String, quantity: Double,
    measuredState: String, portion: ItemPortion?, unit: String = "g"
) -> MealIngredient {
    if let portion {
        return portion.row(
            id: id, label: label, ingredientId: ingredientId, cookingMethod: cookingMethod, quantity: quantity,
            measuredState: measuredState)
    }
    return MealIngredient(
        id: id, label: label, ingredientId: ingredientId, cookingMethod: cookingMethod, quantity: quantity,
        unit: unit, measuredState: measuredState, basePortionG: quantity, portionFactor: 1, servingUnits: [],
        selectedUnit: nil, unitCount: 1, displayUnit: unit, canEatRaw: nil, yieldFactors: [:], imageUrl: nil,
        servingMode: nil)
}
