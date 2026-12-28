// SPDX-License-Identifier: MPL-2.0

// The one rule for a sum of any of the 25 nutrients over several foods. Ported from the sandbox reference
// (`todayCard.ts`); the `nutrient-sum` vector suite is the contract.

/// A sum of one nutrient over several foods, some of which may not know it.
public struct NutrientSum: Equatable, Sendable {
    /// The known values summed, unrounded; nil when no food knows the nutrient.
    public let total: Double?
    /// Some foods know it and some do not: the real sum is at least `total`.
    public let minimum: Bool

    public init(total: Double?, minimum: Bool) {
        self.total = total
        self.minimum = minimum
    }

    /// Rounded half-up to a whole number, as kcal and grams print.
    public var rounded: Int? { total.map { roundHalfUp($0) } }

    public func scaled(by ratio: Double) -> NutrientSum {
        NutrientSum(total: total.map { $0 * ratio }, minimum: minimum)
    }
}

/// Exact when every food knows the value, a minimum when one does not, unknown when none does. No food at all
/// is a real zero. An unknown is never counted as 0.
public func nutrientSum(_ values: [Double?]) -> NutrientSum {
    let known = values.compactMap { $0 }
    if known.isEmpty && !values.isEmpty { return NutrientSum(total: nil, minimum: false) }
    return NutrientSum(total: known.reduce(0, +), minimum: known.count < values.count)
}

/// The energy and macros of several foods, each summed on its own (`nutrientSum`).
public struct MacroSums: Equatable, Sendable {
    public let energyKcal: NutrientSum
    public let proteinG: NutrientSum
    public let carbohydratesG: NutrientSum
    public let fatG: NutrientSum

    public init(_ foods: [MealRecordPayload.Totals]) {
        energyKcal = nutrientSum(foods.map(\.energyKcal))
        proteinG = nutrientSum(foods.map(\.proteinG))
        carbohydratesG = nutrientSum(foods.map(\.carbohydratesG))
        fatG = nutrientSum(foods.map(\.fatG))
    }
}

/// What a screen shows for a value nobody knows.
public let unknownFigure = "—"

/// "≥ 12 g": the text of a sum that is only a minimum; the text alone when it is exact.
public func minimumText(_ text: String, minimum: Bool) -> String {
    minimum ? "≥\u{00A0}\(text)" : text
}

/// "≥ 1 215", "1 215" or "—": a whole figure without its unit.
public func formatWhole(_ value: Int?, lang: String, minimum: Bool = false) -> String {
    guard let value else { return unknownFigure }
    return minimumText(formatGroupedNumber(Double(value), lang: lang), minimum: minimum)
}
