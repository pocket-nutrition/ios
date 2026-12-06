// SPDX-License-Identifier: MPL-2.0

import Foundation

// "Nutriments affichés" (meal-logging topic 1b, decision 11): the ordered nutrients the day card shows.
//
// One list, not two. With daily targets on, the list is the targets' watch list itself, so the picker and the
// Objectifs screen edit the same thing; energy stays in the watch list (its ring) but is never offered here,
// since kcal is always on top of the card. With targets off, the list is stored on its own, and until the
// person changes it, it is the three macros. Nothing is migrated: someone with targets on already sees their
// watch list, and their own list is untouched until they turn targets off. Android has the same rules in
// `NutrientsShown.kt`.

public struct NutrientsShown: Equatable, Sendable {

    /// The card's default choice, and what "Par défaut" goes back to.
    public static let defaultKeys = ["proteinG", "carbohydratesG", "fatG"]

    /// Kept in the watch list, never offered in the list.
    public static let energyKey = "energyKcal"

    /// Every nutrient the API returns, in the schema's order, energy left out.
    public static let catalogue: [String] = NutrientTotals.keys.filter { $0 != energyKey }

    /// The list is the targets' watch list (targets on), or the person's own list (off).
    public let targetsOn: Bool
    /// The targets' watch list as stored there, energy included.
    public let watchKeys: [String]
    /// The person's own list, nil until they change it.
    public let ownKeys: [String]?

    public init(targetsOn: Bool, watchKeys: [String], ownKeys: [String]?) {
        self.targetsOn = targetsOn
        self.watchKeys = watchKeys
        self.ownKeys = ownKeys
    }

    /// The nutrients shown, in the person's order: no energy, no unknown key, no repeat.
    public var chosen: [String] {
        Self.clean(targetsOn ? watchKeys : (ownKeys ?? Self.defaultKeys))
    }

    /// The nutrients not chosen, in the catalogue's order.
    public var others: [String] {
        let picked = Set(chosen)
        return Self.catalogue.filter { !picked.contains($0) }
    }

    /// Whether "Par défaut" would change anything.
    public var isDefault: Bool { chosen == Self.defaultKeys }

    // MARK: - Changes

    /// The same lists with `keys` chosen, written where the list lives: the watch list with targets on (energy
    /// kept where it was), the own list with targets off.
    public func choosing(_ keys: [String]) -> NutrientsShown {
        let picked = Self.clean(keys)
        if targetsOn {
            return NutrientsShown(targetsOn: true, watchKeys: Self.watchKeys(picked, keepingEnergyOf: watchKeys), ownKeys: ownKeys)
        }
        return NutrientsShown(targetsOn: false, watchKeys: watchKeys, ownKeys: picked)
    }

    /// Ticking adds the nutrient at the end of the list; unticking removes it.
    public func toggling(_ key: String) -> NutrientsShown {
        let current = chosen
        return choosing(current.contains(key) ? current.filter { $0 != key } : current + [key])
    }

    /// Moves a chosen nutrient up (negative) or down (positive), stopping at either end.
    public func moving(_ key: String, by offset: Int) -> NutrientsShown {
        var current = chosen
        guard let from = current.firstIndex(of: key) else { return self }
        let to = min(max(from + offset, 0), current.count - 1)
        guard to != from else { return self }
        current.remove(at: from)
        current.insert(key, at: to)
        return choosing(current)
    }

    /// "Par défaut": the three macros.
    public func resetting() -> NutrientsShown { choosing(Self.defaultKeys) }

    // MARK: - Rules

    /// Known keys only, energy dropped, first occurrence kept.
    public static func clean(_ keys: [String]) -> [String] {
        let known = Set(catalogue)
        var out: [String] = []
        for key in keys where known.contains(key) && !out.contains(key) {
            out.append(key)
        }
        return out
    }

    /// The watch list once `chosen` is picked: energy keeps its place (first, in every preset) when the watch
    /// list had it, so the rings keep their kcal ring.
    public static func watchKeys(_ chosen: [String], keepingEnergyOf previous: [String]) -> [String] {
        guard let index = previous.firstIndex(of: energyKey) else { return chosen }
        var keys = chosen
        keys.insert(energyKey, at: min(index, keys.count))
        return keys
    }
}

/// Moves the elements at `source` to just before the element at `destination`, as a list's drag does
/// (SwiftUI's `move(fromOffsets:toOffset:)`, which this Foundation-only target cannot use).
public func moving<Element>(_ elements: [Element], fromOffsets source: IndexSet, toOffset destination: Int) -> [Element] {
    let moved = source.filter { elements.indices.contains($0) }.map { elements[$0] }
    var rest: [Element] = []
    var insertAt = 0
    for (index, element) in elements.enumerated() where !source.contains(index) {
        if index < destination { insertAt += 1 }
        rest.append(element)
    }
    rest.insert(contentsOf: moved, at: min(insertAt, rest.count))
    return rest
}

// MARK: - The own list on disk

/// The own list (targets off) in a small JSON file beside the targets file: `{"version":1,"keys":[…]}`.
/// A missing or unreadable file reads as "never changed", so the card falls back to the three macros.
public struct NutrientsShownFile: Sendable {
    private struct Contents: Codable {
        var version: Int
        var keys: [String]
    }

    public let url: URL

    public init(url: URL) {
        self.url = url
    }

    public func load() -> [String]? {
        guard let data = try? Data(contentsOf: url),
              let contents = try? JSONDecoder().decode(Contents.self, from: data)
        else { return nil }
        return NutrientsShown.clean(contents.keys)
    }

    public func save(_ keys: [String]) throws {
        let data = try JSONEncoder().encode(Contents(version: 1, keys: keys))
        try data.write(to: url, options: .atomic)
    }
}
