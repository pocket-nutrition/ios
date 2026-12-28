// SPDX-License-Identifier: MPL-2.0

import PocketNutritionStrings

// Aujourd'hui's figures (meal-logging topics 1, 1b and 1d): the day's key kcal figure, salt from sodium, the
// value text of each nutrient line of "Bilan du jour", and which lines the card draws. Ported from the
// sandbox reference (`todayCard.ts`); the `kcal-figure`, `salt-from-sodium`, `nutrient-line` and
// `card-lines` vector suites are the contract. The day and slot sums are in `DaySlotTotals.swift`.

// MARK: - Key figure

public struct KcalFigure: Equatable, Sendable {
    public enum Kind: String, Sendable {
        /// The target is not reached yet: "885 kcal restantes".
        case remaining
        /// Past the target: "120 kcal au-delà", ink, never red.
        case beyond
        /// No energy target (targets off): "1 215 kcal aujourd'hui".
        case consumed
    }

    public let kind: Kind
    /// The figure shown big: kcal left, kcal past the target, or kcal eaten. Never negative.
    public let kcal: Int
    /// The day's kcal as shown, rounded half-up once from the unrounded sum.
    public let consumedKcal: Int
    /// The target as shown, whole kcal; nil with targets off.
    public let targetKcal: Int?

    public init(kind: Kind, kcal: Int, consumedKcal: Int, targetKcal: Int?) {
        self.kind = kind
        self.kcal = kcal
        self.consumedKcal = consumedKcal
        self.targetKcal = targetKcal
    }

    /// How far round the ring goes: consumed over target, full past it, nil without a target.
    public var ringFraction: Double? {
        guard let targetKcal, targetKcal > 0 else { return nil }
        return min(Double(consumedKcal) / Double(targetKcal), 1)
    }
}

/// The day's key figure. Consumed and target are each rounded half-up to whole kcal first, and the remaining
/// figure is the difference of those two displayed numbers, so "885 restantes" and "1 215 / 2 100" always add
/// up on screen. A missing or non-positive target means targets are off.
public func kcalFigure(consumedKcal: Double, targetKcal: Double?) -> KcalFigure {
    let consumed = roundHalfUp(consumedKcal)
    guard let targetKcal, targetKcal > 0 else {
        return KcalFigure(kind: .consumed, kcal: consumed, consumedKcal: consumed, targetKcal: nil)
    }
    let target = roundHalfUp(targetKcal)
    let left = target - consumed
    return left >= 0
        ? KcalFigure(kind: .remaining, kcal: left, consumedKcal: consumed, targetKcal: target)
        : KcalFigure(kind: .beyond, kcal: -left, consumedKcal: consumed, targetKcal: target)
}

/// The key figure's two numbers as they print, without their unit. "≥" goes on what was eaten, and on the kcal
/// past the target, which are then a minimum too. The kcal left are a difference, not a sum: they stay plain.
/// Both are "—" when no food of the day knows its energy.
public func kcalFigureTexts(_ figure: KcalFigure, eaten: NutrientSum, lang: String) -> (kcal: String, consumed: String) {
    guard eaten.total != nil else { return (unknownFigure, unknownFigure) }
    return (
        formatWhole(figure.kcal, lang: lang, minimum: eaten.minimum && figure.kind != .remaining),
        formatWhole(figure.consumedKcal, lang: lang, minimum: eaten.minimum)
    )
}

// MARK: - Salt

/// Salt in grams from sodium in mg: sodiumMg x 2.5 / 1000, in that order, rounded half-up to one decimal.
/// Unknown stays unknown.
public func saltFromSodium(_ sodiumMg: Double?) -> Double? {
    guard let sodiumMg else { return nil }
    return Double(roundHalfUp((sodiumMg * 2.5 / 1000) * 10)) / 10
}

// MARK: - Nutrient lines

/// A line's target in the key's own unit. Both bounds nil is no target.
public struct LineTarget: Equatable, Sendable {
    public let min: Double?
    public let max: Double?

    public init(min: Double?, max: Double?) {
        self.min = min
        self.max = max
    }
}

public struct NutrientLine: Equatable, Sendable {
    /// The value text on the right of the line: "62 / 75 g", "49 g", "0,5 g · limite 5 g", "—".
    public let text: String
    /// Whether the line draws a thin bar: only when a target exists.
    public let bar: Bool
    /// A limit (max only): the bar is ink, and the text says "limite".
    public let limit: Bool

    public init(text: String, bar: Bool, limit: Bool) {
        self.text = text
        self.bar = bar
        self.limit = limit
    }
}

private func lineUnit(_ key: String) -> String {
    if key.hasSuffix("Kcal") { return "kcal" }
    if key.hasSuffix("Ug") { return "µg" }
    if key.hasSuffix("Mg") { return "mg" }
    return "g"
}

/// The value text of one card line, and whether it has a bar.
///
/// kcal and g whole, mg and µg one decimal, all half-up; sodium becomes salt in g, one decimal (its target
/// too). Unknown total: "—". No target: "17 g". Limit (max only): "0,5 g · limite 5 g". Any other target:
/// "17 / 25 g" against min, else max, the same reference as day-progress's percent. A U+00A0 no-break space joins
/// every figure to its unit.
/// A total that is only a minimum (`nutrientSum`) gets "≥" in front: "≥ 17 / 25 g".
public func nutrientLine(
    lang: String, nutrientKey: String, total: Double?, minimum: Bool = false, target: LineTarget?
) -> NutrientLine {
    let isSalt = nutrientKey == "sodiumMg"
    let unit = isSalt ? "g" : lineUnit(nutrientKey)
    func round(_ value: Double) -> Double {
        if isSalt { return saltFromSodium(value) ?? 0 }
        return unit == "kcal" || unit == "g" ? Double(roundHalfUp(value)) : Double(roundHalfUp(value * 10)) / 10
    }
    func show(_ value: Double) -> String { formatGroupedNumber(round(value), lang: lang) }
    let min = target?.min
    let max = target?.max

    guard let total else { return NutrientLine(text: unknownFigure, bar: false, limit: false) }
    let eaten = minimumText(show(total), minimum: minimum)
    if min == nil && max == nil {
        return NutrientLine(text: "\(eaten)\u{00A0}\(unit)", bar: false, limit: false)
    }
    if min == nil, let max {
        let text = AppTexts(language: lang)
            .dayCardLineLimit(value: "\(eaten)\u{00A0}\(unit)", limit: "\(show(max))\u{00A0}\(unit)")
        return NutrientLine(text: text, bar: true, limit: true)
    }
    let reference = min ?? max ?? 0
    return NutrientLine(text: "\(eaten) / \(show(reference))\u{00A0}\(unit)", bar: true, limit: false)
}

// MARK: - Card lines

public struct CardLines: Equatable, Sendable {
    public enum Layout: String, Sendable {
        /// Topic 1's card: grams in three columns, or the macro bars beside the ring.
        case compact
        /// One line per nutrient, at most `maxCardLines`.
        case list
    }

    public let layout: Layout
    /// The nutrients drawn on the card, in the person's order.
    public let shown: [String]
    /// Chosen nutrients left for Détail du jour.
    public let hidden: Int
    /// The last row's label ("Voir les 4 autres"), nil when nothing is hidden.
    public let more: String?

    public init(layout: Layout, shown: [String], hidden: Int, more: String?) {
        self.layout = layout
        self.shown = shown
        self.hidden = hidden
        self.more = more
    }
}

/// At most this many nutrient lines on the card.
public let maxCardLines = 6

/// Which chosen nutrients the day card draws. kcal is always on top and never a line, so energyKcal is
/// dropped from the choice, as are repeats. Up to three: the compact card. More: the list, capped at six lines,
/// then "Voir les N autres" ("Voir l’autre" for one) for the rest.
public func cardLines(_ chosen: [String], lang: String) -> CardLines {
    var keys: [String] = []
    for key in chosen where key != "energyKcal" && !keys.contains(key) {
        keys.append(key)
    }
    let shown = Array(keys.prefix(maxCardLines))
    let hidden = keys.count - shown.count
    let more = hidden == 0 ? nil : AppTexts(language: lang).dayCardSeeOthers(hidden)
    return CardLines(layout: keys.count <= 3 ? .compact : .list, shown: shown, hidden: hidden, more: more)
}
