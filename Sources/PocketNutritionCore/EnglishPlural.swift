// SPDX-License-Identifier: MPL-2.0

/// Pluralises an English ingredient label for a count.
///
/// **A genuinely different rule from `frenchPlural`, not a translation of it.** English keeps the
/// singular only at exactly 1 — "1.5 carrots" and "0.5 carrots" are both plural — where French keeps
/// the singular below 2. A port that reuses `frenchPlural`'s threshold for English text produces
/// "1.5 carrot", which is wrong.
///
/// **This is deliberately naive, and every client is required to be naive in the same way**, for the
/// same reason `frenchPlural` is: the real forms belong in Knowledge, under `set_ingredient_plural`.
///
/// Pinned by the `english-plural` suite of the shared behavioural corpus.
public func englishPlural(_ label: String, count: Double) -> String {
    guard count != 1, !label.hasSuffix("s") else { return label }
    return label + "s"
}

/// Pluralises a food's label for `count` with the rule of the language the label is written in, which is not
/// always the app's: a German app shows "cuillère" when Knowledge has no German name yet. A language without
/// a rule here keeps the label as it is; its real plurals belong in Knowledge.
public func pluralize(_ label: LocalizedText, count: Double) -> String {
    switch label.lang {
    case "en": englishPlural(label.text, count: count)
    case "fr": frenchPlural(label.text, count: count)
    default: label.text
    }
}
