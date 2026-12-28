// SPDX-License-Identifier: MPL-2.0

import Foundation
import Testing

@testable import PocketNutritionMessages
import PocketNutritionStrings

/// The shared cases of the contract, read from the source checkout like the vectors.
private struct SharedCases: Decodable {
    struct Case: Decodable {
        let id: String
        let language: String
        let key: String
        let args: [String: Argument]
        let expected: String
    }

    enum Argument: Decodable {
        case text(String), count(Int)

        init(from decoder: any Decoder) throws {
            let container = try decoder.singleValueContainer()
            if let number = try? container.decode(Int.self) { self = .count(number) } else {
                self = .text(try container.decode(String.self))
            }
        }

        var message: MessageArgument {
            switch self {
            case .text(let text): .text(text)
            case .count(let number): .count(number)
            }
        }
    }

    struct Plural: Decodable {
        let language: String
        let one: [Int]?
        let many: [Int]?
        let other: [Int]
    }

    let languages: [String: [String: String]]
    let messages: [Case]
    let plurals: [Plural]
}

private let strings = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    .appendingPathComponent("contract/data/strings")

private func read<T: Decodable>(_ type: T.Type, _ path: String) throws -> T {
    try JSONDecoder().decode(type, from: Data(contentsOf: strings.appendingPathComponent(path)))
}

/// The shipped catalogue plus the contract's test language, as it would ship: partial, never complete.
private func catalogWithGerman(hasBeenComplete: Bool = false) throws -> MessageCatalog {
    let german = MessageLanguage(
        code: "de", name: "Deutsch", isComplete: false, hasBeenComplete: hasBeenComplete,
        plural: { $0 == 1 ? .one : .other }, texts: try read([String: String].self, "test/de.json"))
    return MessageCatalog(languages: MessageCatalog.shipped.languages + [german])
}

@Suite("Messages")
struct MessageCatalogTests {
    @Test("every shared case reads as the contract says")
    func sharedCases() throws {
        let shared = try read(SharedCases.self, "test/messages.json")
        let catalog = MessageCatalog(languages: shared.languages.map { code, texts in
            MessageLanguage(
                code: code, name: code, isComplete: true, hasBeenComplete: true,
                plural: MessageCatalog.shipped.language(code)!.plural, texts: texts)
        })
        #expect(shared.messages.count >= 16)
        for test in shared.messages {
            let text = catalog.text(test.key, in: test.language, test.args.mapValues(\.message))
            #expect(text == test.expected, "\(test.id)")
        }
    }

    @Test("the generated plural rules agree with the shared samples")
    func plurals() throws {
        for sample in try read(SharedCases.self, "test/messages.json").plurals {
            guard let language = MessageCatalog.shipped.language(sample.language) else { continue }
            for n in sample.one ?? [] { #expect(language.plural(n) == .one, "\(sample.language) \(n)") }
            for n in sample.many ?? [] { #expect(language.plural(n) == .many, "\(sample.language) \(n)") }
            for n in sample.other { #expect(language.plural(n) == .other, "\(sample.language) \(n)") }
        }
    }

    @Test("a text that is not a message is not read as one")
    func invalid() {
        for source in ["{", "{name", "a}", "{count, plural, other {#}", "'{never closed", "{a, select, other {x}}"] {
            #expect(Message(source) == nil, "\(source)")
        }
    }

    @Test("every shipped text can be read, in every language")
    func shippedTextsParse() {
        for language in MessageCatalog.shipped.languages {
            for (key, text) in language.texts { #expect(Message(text) != nil, "\(language.code) \(key)") }
        }
    }

    @Test("English and French ship complete")
    func shippedLanguages() {
        let languages = MessageCatalog.shipped.languages
        #expect(languages.prefix(2).map(\.name) == ["English", "Français"])
        #expect(languages.prefix(2).allSatisfy { $0.isComplete && $0.hasBeenComplete })
    }

    @Test("a partial language shows its own texts, and English for the others")
    func englishFallback() throws {
        let german = AppTexts(language: "de", catalog: try catalogWithGerman())
        #expect(german.tabsToday == "Heute")
        #expect(german.dishesIngredients(1) == "1 Zutat")
        #expect(german.dishesIngredients(2) == "2 Zutaten")
        #expect(german.tabsDishes == AppTexts(language: "en").tabsDishes)
        #expect(german.dishesServings(0) == "0 portions")
        #expect(german.catalog.languageOfText("tabs.today", in: "de") == "de")
        #expect(german.catalog.languageOfText("tabs.dishes", in: "de") == "en")
    }

    @Test("Automatic stays in English on a phone in a language that was never complete")
    func automatic() throws {
        let beta = try catalogWithGerman()
        #expect(beta.effectiveLanguage(chosen: nil, device: "de") == "en")
        #expect(beta.effectiveLanguage(chosen: "de", device: "de") == "de")
        #expect(beta.effectiveLanguage(chosen: "de", device: "fr") == "de")
        #expect(beta.effectiveLanguage(chosen: nil, device: "fr") == "fr")
        #expect(beta.effectiveLanguage(chosen: nil, device: "fr-CH") == "fr")
        #expect(beta.effectiveLanguage(chosen: nil, device: "de-AT") == "en")
        #expect(beta.effectiveLanguage(chosen: nil, device: "en") == "en")
        #expect(beta.effectiveLanguage(chosen: nil, device: "ja") == "en")
        #expect(beta.effectiveLanguage(chosen: nil, device: nil) == "en")
        #expect(beta.effectiveLanguage(chosen: "ja", device: "fr") == "fr")
    }

    @Test("Automatic keeps a language that was complete once, with its beta badge back")
    func automaticAfterCompletion() throws {
        let catalog = try catalogWithGerman(hasBeenComplete: true)
        #expect(catalog.effectiveLanguage(chosen: nil, device: "de") == "de")
        #expect(catalog.language("de")?.isComplete == false)
    }
}
