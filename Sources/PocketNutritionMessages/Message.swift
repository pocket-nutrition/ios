// SPDX-License-Identifier: MPL-2.0

/// One text of the copy deck, read from its ICU MessageFormat source: text, `{name}` and
/// `{count, plural, …}`, with ICU's apostrophe quoting. That is all the deck uses, and its check refuses the rest.
///
/// Pinned by `contract/data/strings/test/messages.json`, which Android's reader passes too.
struct Message {
    indirect enum Part {
        case text(String)
        case argument(String)
        /// `#`, the counted number.
        case count
        case plural(argument: String, branches: [(selector: String, message: Message)])
    }

    let parts: [Part]

    /// Nil when the source is not a message. The contract's check makes that impossible for a shipped text.
    init?(_ source: String) {
        var reader = Reader(source)
        guard let message = reader.message(inPlural: false), reader.isAtEnd else { return nil }
        self = message
    }

    fileprivate init(parts: [Part]) {
        self.parts = parts
    }

    func formatted(
        _ arguments: [String: MessageArgument], plural: (Int) -> PluralCategory, counted: Int? = nil
    ) -> String {
        parts.map { part in
            switch part {
            case .text(let text): return text
            case .count: return counted.map(String.init) ?? "#"
            case .argument(let name): return arguments[name]?.string ?? "{\(name)}"
            case .plural(let name, let branches):
                guard case .count(let number)? = arguments[name] else { return "{\(name)}" }
                let branch = branches.first { $0.selector == "=\(number)" }
                    ?? branches.first { $0.selector == plural(number).rawValue }
                    ?? branches.first { $0.selector == PluralCategory.other.rawValue }
                return branch?.message.formatted(arguments, plural: plural, counted: number) ?? "{\(name)}"
            }
        }.joined()
    }
}

/// What a placeholder is filled with. Only a `count` can choose a plural form.
public enum MessageArgument: Sendable {
    case text(String)
    case count(Int)

    var string: String {
        switch self {
        case .text(let text): text
        case .count(let number): String(number)
        }
    }
}

/// CLDR's plural cases, spelled as ICU spells them.
public enum PluralCategory: String, Sendable {
    case zero, one, two, few, many, other
}

private struct Reader {
    private let source: [Character]
    private var at = 0

    init(_ source: String) {
        self.source = Array(source)
    }

    var isAtEnd: Bool { at == source.count }
    private var current: Character? { at < source.count ? source[at] : nil }
    private var following: Character? { at + 1 < source.count ? source[at + 1] : nil }

    /// Reads up to the end or to the brace that closes the branch this message is in.
    mutating func message(inPlural: Bool) -> Message? {
        var parts: [Message.Part] = []
        var text = ""
        func isSyntax(_ character: Character?) -> Bool {
            character == "{" || character == "}" || (inPlural && character == "#")
        }
        while let character = current, character != "}" {
            if character == "'" {
                if following == "'" {
                    text.append("'")
                    at += 2
                } else if isSyntax(following) {
                    guard let quoted = quotation() else { return nil }
                    text += quoted
                } else {
                    text.append("'")
                    at += 1
                }
            } else if isSyntax(character) {
                if !text.isEmpty { parts.append(.text(text)) }
                text = ""
                at += 1
                if character == "#" {
                    parts.append(.count)
                } else {
                    guard let argument = argument() else { return nil }
                    parts.append(argument)
                }
            } else {
                text.append(character)
                at += 1
            }
        }
        if !text.isEmpty { parts.append(.text(text)) }
        return Message(parts: parts)
    }

    private mutating func quotation() -> String? {
        var quoted = ""
        at += 1
        while let character = current {
            if character != "'" {
                quoted.append(character)
                at += 1
            } else if following == "'" {
                quoted.append("'")
                at += 2
            } else {
                at += 1
                return quoted
            }
        }
        return nil
    }

    private mutating func argument() -> Message.Part? {
        guard let name = word() else { return nil }
        if take("}") { return .argument(name) }
        guard take(","), word() == "plural", take(",") else { return nil }
        var branches: [(selector: String, message: Message)] = []
        while !take("}") {
            guard let selector = word(), take("{"), let message = message(inPlural: true), take("}") else { return nil }
            branches.append((selector, message))
        }
        return .plural(argument: name, branches: branches)
    }

    /// An argument name, a keyword or a plural selector such as `one` or `=0`.
    private mutating func word() -> String? {
        skipSpaces()
        let start = at
        while let character = current, character.isLetter || character.isNumber || character == "=" { at += 1 }
        return at > start ? String(source[start..<at]) : nil
    }

    private mutating func take(_ character: Character) -> Bool {
        skipSpaces()
        guard current == character else { return false }
        at += 1
        return true
    }

    private mutating func skipSpaces() {
        while current?.isWhitespace == true { at += 1 }
    }
}
