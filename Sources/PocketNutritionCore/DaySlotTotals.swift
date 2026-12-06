// SPDX-License-Identifier: MPL-2.0

// The day's figures as the Journal (and later Aujourd'hui) prints them: sums per slot and for the day, and
// numbers grouped by thousands. Ported from the sandbox reference (`todayCard.ts`); the `day-slot-totals`,
// `grouped-number` and `kcal-text` vector suites are the contract.

/// One saved meal as far as the day's sums go: its slot and its saved totals.
public struct SlotMeal: Equatable, Sendable {
    public let slot: MealSlot
    public let energyKcal: Double
    public let proteinG: Double
    public let carbohydratesG: Double
    public let fatG: Double

    public init(slot: MealSlot, energyKcal: Double, proteinG: Double, carbohydratesG: Double, fatG: Double) {
        self.slot = slot
        self.energyKcal = energyKcal
        self.proteinG = proteinG
        self.carbohydratesG = carbohydratesG
        self.fatG = fatG
    }
}

/// Whole kcal and whole grams, each rounded half-up once from its own unrounded sum.
public struct Sums: Equatable, Sendable {
    /// The number of meals summed. 0 means "Pas encore noté", never "0 kcal".
    public let meals: Int
    public let energyKcal: Int
    public let proteinG: Int
    public let carbohydratesG: Int
    public let fatG: Int

    public init(meals: Int, energyKcal: Int, proteinG: Int, carbohydratesG: Int, fatG: Int) {
        self.meals = meals
        self.energyKcal = energyKcal
        self.proteinG = proteinG
        self.carbohydratesG = carbohydratesG
        self.fatG = fatG
    }
}

public struct SlotSums: Equatable, Sendable {
    public let slot: MealSlot
    public let sums: Sums

    public init(slot: MealSlot, sums: Sums) {
        self.slot = slot
        self.sums = sums
    }
}

public struct DaySums: Equatable, Sendable {
    /// Always the four slots, in the order the screens list them.
    public let slots: [SlotSums]
    public let day: Sums

    public init(slots: [SlotSums], day: Sums) {
        self.slots = slots
        self.day = day
    }
}

/// The order of the slot rows, on Aujourd'hui and in the Journal.
public let slotOrder: [MealSlot] = [.breakfast, .lunch, .snack, .dinner]

private func sum(_ meals: [SlotMeal]) -> Sums {
    func add(_ pick: (SlotMeal) -> Double) -> Int { roundHalfUp(meals.reduce(0) { $0 + pick($1) }) }
    return Sums(
        meals: meals.count, energyKcal: add(\.energyKcal), proteinG: add(\.proteinG),
        carbohydratesG: add(\.carbohydratesG), fatG: add(\.fatG))
}

/// Sums per slot and for the day, summed in input order. The day is rounded once from the raw sum, not
/// added up from the rounded slots, so it can differ from them by one.
public func daySums(_ meals: [SlotMeal]) -> DaySums {
    DaySums(
        slots: slotOrder.map { slot in SlotSums(slot: slot, sums: sum(meals.filter { $0.slot == slot })) },
        day: sum(meals))
}

/// A number already rounded, as the day line, the slot headers and the food rows print it: decimal comma
/// (fr) or point (en), and the integer part grouped by three from 1000 up, with U+202F NARROW NO-BREAK
/// SPACE (fr) or a comma (en). Not a locale formatter, for the reason `formatFrenchNumber` gives:
/// stringify, group, substitute.
public func formatGroupedNumber(_ value: Double, lang: String) -> String {
    let text = formatEnglishNumber(value)
    let negative = text.hasPrefix("-")
    let unsigned = negative ? String(text.dropFirst()) : text
    let parts = unsigned.split(separator: ".", maxSplits: 1, omittingEmptySubsequences: false)
    let whole = Array(parts[0])
    var groups: [String] = []
    var end = whole.count
    while end > 0 {
        groups.insert(String(whole[max(0, end - 3)..<end]), at: 0)
        end -= 3
    }
    let french = lang != "en"
    let grouped = groups.joined(separator: french ? "\u{202F}" : ",")
    let decimal = parts.count > 1 ? (french ? "," : ".") + parts[1] : ""
    return (negative ? "-" : "") + grouped + decimal
}

/// "1 215 kcal": a whole kcal figure, grouped, then U+00A0 NO-BREAK SPACE so the figure and its unit never
/// wrap apart (`kcal-text`, website#225).
public func formatKcal(_ value: Int, lang: String) -> String {
    "\(formatGroupedNumber(Double(value), lang: lang))\u{00A0}kcal"
}
