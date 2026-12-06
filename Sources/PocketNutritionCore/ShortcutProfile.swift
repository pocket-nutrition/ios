// SPDX-License-Identifier: MPL-2.0

/// One quick button under the value field.
///
/// `emoji` is optional and genuinely absent rather than empty for an unrecognised unit — the corpus
/// emits no `emoji` key at all in that case, and the distinction matters: a port that substitutes ""
/// or a placeholder glyph renders a gap where the design expects nothing.
///
/// `pack` is a product's whole pack, in the display unit (website#215): it sets the portion, like a
/// multiplier at `grams / basePortionG`.
public enum Shortcut: Equatable, Sendable {
    case multiplier(label: String, factor: Double)
    case increment(label: String, emoji: String?, grams: Int)
    case pack(label: String, grams: Int)
}

/// The row of at most four quick buttons under the value field.
///
/// Two shapes:
///
/// - **No usable serving unit** → the three base-portion multipliers, Demi / 1 Part / Double. Three
///   entries, not four: no anchor is added on this path, because the multipliers already include 1.
/// - **At least one** → a single "1 Part" anchor followed by up to three Knowledge increments, in
///   whatever order Knowledge returned them. They are deliberately not sorted by weight.
///
/// Two filters decide "usable". The item unit is excluded, because a countable thing is already
/// covered by the multipliers and offering "1 carotte" beside "1 Part" is the same button twice. A
/// product's `package` and `serving` units are excluded too: the API's `servingG`, `basePortionG` here,
/// already is the serving resolved from them (website#215). And a unit whose weight rounds below 1 is
/// dropped, because a 0,2 g pinch is a button that adds nothing. Either filter can empty the list, and
/// when it does the multipliers come back — which is how the stated invariant holds: **the result
/// always has between 2 and 4 entries.**
///
/// The pack comes back as a last chip, "Le paquet", when its amount differs from `basePortionG` after
/// rounding; it takes one of the four places. Without `basePortionG` the pack always gets its chip.
///
/// Pinned by the `shortcut-profile`/`shortcut-profile-en` suites of the shared behavioural corpus.
public func shortcutProfile(
    servingUnits: [ServingUnit], displayUnit: String, basePortionG: Double? = nil, lang: String
) -> [Shortcut] {
    let tail = packShortcut(servingUnits: servingUnits, displayUnit: displayUnit, basePortionG: basePortionG, lang: lang)
        .map { [$0] } ?? []
    let increments = servingUnits
        .filter { !portionUnits.contains($0.unit) }
        .map { (unit: $0, grams: roundHalfUp(measure($0, displayUnit: displayUnit))) }
        .filter { $0.grams >= 1 }
        .prefix(maximumIncrements - tail.count)
        .map {
            Shortcut.increment(
                label: pickLocalized($0.unit.labels, preferring: lang) ?? $0.unit.unit,
                emoji: servingUnitEmoji($0.unit.unit),
                grams: $0.grams
            )
        }

    guard !increments.isEmpty else { return baseMultipliers(for: lang) + tail }
    let onePartLabel = lang == "en" ? "1 Serving" : "1 Part"
    return [Shortcut.multiplier(label: onePartLabel, factor: 1)] + increments + tail
}

/// Units that are the base portion itself rather than an amount to add to it: the countable item, the
/// product's pack and the manufacturer's serving.
private let portionUnits: Set<String> = ["item", "package", "serving"]

/// The "Le paquet" chip: none without a pack, with an empty one, or when the pack is 1 Part already.
private func packShortcut(
    servingUnits: [ServingUnit], displayUnit: String, basePortionG: Double?, lang: String
) -> Shortcut? {
    guard let pack = servingUnits.first(where: { $0.unit == "package" }) else { return nil }
    let grams = roundHalfUp(measure(pack, displayUnit: displayUnit))
    guard grams >= 1 else { return nil }
    if let basePortionG, grams == roundHalfUp(basePortionG) { return nil }
    return .pack(label: lang == "en" ? "Whole pack" : "Le paquet", grams: grams)
}

/// Which of the two weights a unit contributes.
///
/// **A naming wart worth knowing before porting.** For a volume food the increment comes from
/// `volumeMl` while the output field is still called `grams`. Reading `grams` for a millilitre food
/// gives 0, the unit is then dropped as sub-gram, and the row silently degrades to the multipliers —
/// no error anywhere.
private func measure(_ unit: ServingUnit, displayUnit: String) -> Double {
    displayUnit == "ml" ? unit.volumeMl : unit.grams
}

/// Rounded once, here, with the half-up rule: 15,5 g becomes 16 rather than 15. The unit keeps its
/// precise weight in Knowledge; only the button is rounded.
///
/// The fallback path when nothing is usable, per language. Note these three labels differ from the
/// anchor ladder's — `portionAnchors.half` is "Demi" and `.onePart` is "1 Part", where the ladder
/// uses "Petite" and "1 part" with a lowercase p. Two similar-looking sets that are not the same set,
/// in either language.
private func baseMultipliers(for lang: String) -> [Shortcut] {
    lang == "en" ? baseMultipliersEn : baseMultipliersFr
}

private let baseMultipliersFr: [Shortcut] = [
    .multiplier(label: "Demi", factor: 0.5),
    .multiplier(label: "1 Part", factor: 1),
    .multiplier(label: "Double", factor: 2),
]

private let baseMultipliersEn: [Shortcut] = [
    .multiplier(label: "Half", factor: 0.5),
    .multiplier(label: "1 Serving", factor: 1),
    .multiplier(label: "Double", factor: 2),
]

/// One anchor plus three increments fills the row.
private let maximumIncrements = 3

/// Cosmetic icon per serving-unit type, hardcoded because this is a pure function over a closed
/// vocabulary — and pinned entry by entry by the `serving-unit-emoji` suite, so drift fails a test.
///
/// Seven of the ten units in `pocket-nutrition/knowledge/serving_unit_types.yaml` carry a glyph.
/// `shot`, `bowl` and `scoop` deliberately do not: none has an unambiguous glyph, 🥣 is already the
/// cup, and a wrong icon is worse than none. A unit outside the vocabulary is treated the same way, so
/// nothing here ever needs a placeholder.
///
/// Before contracts 1.3.0 the corpus pinned only three of these entries, so this table was shipped
/// incomplete. Filling it in from the sandbox was not an option — that repo was AGPL-3.0 to this one's
/// MPL-2.0 — so the map was pinned upstream as its own suite instead. Adding a glyph still means a
/// vector first.
public func servingUnitEmoji(_ unit: String) -> String? {
    switch unit {
    case "pinch": return "🤏"
    case "teaspoon", "tablespoon": return "🥄"
    case "cup": return "🥣"
    case "handful": return "✊"
    case "small_handful": return "🤲"
    case "glass": return "🥛"
    default: return nil
    }
}
