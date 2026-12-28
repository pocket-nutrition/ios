// SPDX-License-Identifier: MPL-2.0

/// One language of the copy deck: its texts and what the language setting needs to know about it.
public struct MessageLanguage: Sendable {
    public let code: String
    /// The language's own name, "Deutsch": it is what the language list shows, in every language.
    public let name: String
    /// Every text is translated today. A language that is not complete is shown with a beta badge.
    public let isComplete: Bool
    /// It was complete once. Automatic follows the phone's language from then on, even when newer texts are
    /// not translated yet.
    public let hasBeenComplete: Bool
    let plural: @Sendable (Int) -> PluralCategory
    let texts: [String: String]

    public init(
        code: String, name: String, isComplete: Bool, hasBeenComplete: Bool,
        plural: @escaping @Sendable (Int) -> PluralCategory, texts: [String: String]
    ) {
        self.code = code
        self.name = name
        self.isComplete = isComplete
        self.hasBeenComplete = hasBeenComplete
        self.plural = plural
        self.texts = texts
    }
}

/// The texts of every language, and the two rules they share: a missing text is shown in English, and
/// Automatic follows the phone only to a language that has been complete.
public struct MessageCatalog: Sendable {
    /// The language texts fall back to.
    public static let sourceLanguage = "en"

    public let languages: [MessageLanguage]
    private let byCode: [String: MessageLanguage]

    public init(languages: [MessageLanguage]) {
        self.languages = languages
        byCode = Dictionary(languages.map { ($0.code, $0) }, uniquingKeysWith: { first, _ in first })
    }

    public func language(_ code: String) -> MessageLanguage? { byCode[code] }

    /// The text of `key` in `language`, else in English, else the key itself.
    public func text(_ key: String, in language: String, _ arguments: [String: MessageArgument] = [:]) -> String {
        guard let found = lookUp(key, in: language) else { return key }
        guard found.text.contains(where: { $0 == "{" || $0 == "'" }) else { return found.text }
        return Message(found.text)?.formatted(arguments, plural: found.language.plural) ?? found.text
    }

    /// The language `text` answers in: `language`, or English when it does not have the text.
    public func languageOfText(_ key: String, in language: String) -> String {
        lookUp(key, in: language)?.language.code ?? Self.sourceLanguage
    }

    /// The language the app shows. `chosen` is the person's own choice, nil for Automatic; `device` the
    /// phone's, as a tag such as "de-AT": the closest language of the deck answers, "de-AT" before "de".
    /// A choice this build does not have, such as a language a later version withdrew, counts as Automatic.
    public func effectiveLanguage(chosen: String?, device: String?) -> String {
        if let chosen, byCode[chosen] != nil { return chosen }
        var tag = device?.split(separator: "-") ?? []
        while !tag.isEmpty {
            let code = tag.joined(separator: "-")
            if byCode[code]?.hasBeenComplete == true { return code }
            tag.removeLast()
        }
        return Self.sourceLanguage
    }

    private func lookUp(_ key: String, in code: String) -> (text: String, language: MessageLanguage)? {
        for candidate in [code, Self.sourceLanguage] {
            if let language = byCode[candidate], let text = language.texts[key] { return (text, language) }
        }
        return nil
    }
}
