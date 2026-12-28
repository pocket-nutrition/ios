// SPDX-License-Identifier: MPL-2.0

import Foundation

// The arithmetic behind the summary at the top of a meal's page (proposal E, design
// products/proposals/sheet-stack.md): where a meal sits in its day, a selected food alone, the food's live figures
// while its weight changes, and the rows to light up when the add screen closes. Android has the same rules.

/// One bar or ring of the summary, as fractions of the target (0…1): the day eaten so far (drawn pale), and the
/// meal's or the food's own part (drawn leaf), which ends where the day's ends.
public struct SummaryBar: Equatable, Sendable {
    /// How far the day's pale part reaches. 0 when only the part is drawn (a food alone).
    public let rest: Double
    public let partStart: Double
    public let partEnd: Double

    public init(rest: Double, partStart: Double, partEnd: Double) {
        self.rest = rest
        self.partStart = partStart
        self.partEnd = partEnd
    }
}

/// The meal within its day against `reference` (the target's min, else its max): the day's part, and the meal's at
/// its end. Past the target the day fills the bar and the meal keeps its own length, at the end. Nil without a
/// usable reference.
public func mealInDayBar(day: Double, meal: Double, reference: Double?) -> SummaryBar? {
    guard let reference, reference > 0 else { return nil }
    let end = clampFraction(day / reference)
    let start = max(0, end - clampFraction(meal / reference))
    return SummaryBar(rest: end, partStart: start, partEnd: end)
}

/// A food alone against `reference`: its part only, from the start.
public func foodBar(food: Double, reference: Double?) -> SummaryBar? {
    guard let reference, reference > 0 else { return nil }
    return SummaryBar(rest: 0, partStart: 0, partEnd: clampFraction(food / reference))
}

/// A target's reference for a bar: its min, else its max (as `dayProgress` reads it).
public func summaryReference(min: Double?, max: Double?) -> Double? {
    min ?? max
}

/// A food's figures at the weight on screen, before the server has answered for it: its last figures scaled by the
/// weight. Only for the same food cooked and weighed the same way; nil otherwise (the summary then waits for the
/// answer), and for a saved weight that tells nothing.
public func liveFoodNutrients(
    _ saved: MealNutrients, savedQuantity: Double, quantity: Double, sameCookingAndState: Bool
) -> MealNutrients? {
    guard sameCookingAndState, savedQuantity > 0, quantity >= 0 else { return nil }
    if quantity == savedQuantity { return saved }
    let ratio = quantity / savedQuantity
    return MealNutrients(saved.nutrients.mapValues { $0 * ratio })
}

/// The slot's foods that were not there when the add screen opened, in the slot's order: the rows to light up.
public func freshFoodIds(before: Set<String>, after: [String]) -> [String] {
    after.filter { !before.contains($0) }
}

private func clampFraction(_ value: Double) -> Double {
    guard value.isFinite else { return 0 }
    return Swift.min(1, Swift.max(0, value))
}
