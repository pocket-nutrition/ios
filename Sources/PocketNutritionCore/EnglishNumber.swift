// SPDX-License-Identifier: MPL-2.0

import Foundation

/// Renders a number the way the English UI writes it: a decimal point, and no decimal part at all on
/// a whole number — the mirror image of `formatFrenchNumber`.
///
/// **Do not reach for `NumberFormatter` here**, for the same reason `formatFrenchNumber` does not:
/// a locale-aware formatter inserts thousands separators that vary by platform and OS version. The
/// rule is pinned as "stringify, then leave the dot alone", which needs no formatter at all.
///
/// Pinned by the `english-number` suite of the shared behavioural corpus.
public func formatEnglishNumber(_ value: Double) -> String {
    if value == value.rounded() {
        return String(Int(value))
    }
    return String(value)
}

/// Formats `value` in whichever language `lang` names. The one dispatcher every call site routes through: the
/// shared vectors pin English and French, the platform writes the other languages.
public func formatNumber(_ value: Double, lang: String) -> String {
    switch lang {
    case "en": formatEnglishNumber(value)
    case "fr": formatFrenchNumber(value)
    default: formatLocaleNumber(value, lang: lang, grouped: false)
    }
}

/// A number as the platform writes it in `lang`, for the languages no vector pins. Every decimal is kept: the
/// caller has already rounded.
func formatLocaleNumber(_ value: Double, lang: String, grouped: Bool) -> String {
    let formatter = NumberFormatter()
    formatter.locale = Locale(identifier: lang)
    formatter.numberStyle = .decimal
    formatter.usesGroupingSeparator = grouped
    formatter.maximumFractionDigits = 15
    return formatter.string(from: NSNumber(value: value)) ?? formatEnglishNumber(value)
}
