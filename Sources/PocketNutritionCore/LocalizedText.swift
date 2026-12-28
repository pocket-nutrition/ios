// SPDX-License-Identifier: MPL-2.0

/// One piece of text in one language. The single shape every multilingual field on the wire uses —
/// `ServingUnit.labels`, `IngredientDetail.names`/`.aliases`, `IngredientSuggestion.unitLabels` — in
/// place of what used to be a fixed `xxxFr`/`xxxEn` field pair per piece of text.
///
/// The point of the shape: a third language is a knowledge-base data change only. Nothing that reads
/// a `[LocalizedText]` needs to know how many languages exist or what their codes are.
public struct LocalizedText: Equatable, Sendable, Decodable {
    public let lang: String
    public let text: String

    public init(lang: String, text: String) {
        self.lang = lang
        self.text = text
    }
}

/// Picks the entry for `lang`, else English, else French, else the first there is, the same order as the
/// server. The one place this resolution rule is defined on this platform.
public func pickLocalizedText(_ items: [LocalizedText], preferring lang: String) -> LocalizedText? {
    for code in [lang, "en", "fr"] {
        if let match = items.first(where: { $0.lang == code }) { return match }
    }
    return items.first
}

/// The text of `pickLocalizedText`, for a caller that does not need to know its language.
public func pickLocalized(_ items: [LocalizedText], preferring lang: String) -> String? {
    pickLocalizedText(items, preferring: lang)?.text
}
