// SPDX-License-Identifier: MPL-2.0

import Foundation

// The add screen's filters while typing (meal-logging topic 3, decision 12; website#211): the pills Tout ·
// Aliments · Vendu en magasin · Mes plats. Mes plats filters the phone's dishes by name; Aliments and Vendu en
// magasin filter the API results by their `productType`; Tout lists the foods, then two products (T3). The
// `search-filter`, `dish-name-match`, `search-filter-counts` and `tout-sections` suites are the contract;
// Android's `SearchFilter.kt` is the same rules.

/// The pills shown while the search field holds text, in their on-screen order (website#211): the products
/// pill third, so its longer name is never cut by the screen edge.
public enum SearchPill: String, CaseIterable, Sendable {
    case all, foods, products, dishes
}

/// Which catalogue pill an API result belongs to: "ingredient" and "recipe" are Aliments, "off_product" is
/// Vendu en magasin. Anything else, including no value at all, is in neither and shows under Tout only.
public func searchFilter(productType: String?) -> SearchPill? {
    switch productType {
    case "ingredient", "recipe": .foods
    case "off_product": .products
    default: nil
    }
}

/// A dish name or a typed query, folded for matching: accents removed (NFD, combining marks U+0300–U+036F
/// dropped), lower case, œ → oe, æ → ae, ’ → ', whitespace runs collapsed to one space, trimmed.
public func foldDishName(_ text: String) -> String {
    var scalars = String.UnicodeScalarView()
    for scalar in text.decomposedStringWithCanonicalMapping.unicodeScalars
    where !(0x300...0x36F).contains(scalar.value) {
        scalars.append(scalar)
    }
    let lowered = String(scalars).lowercased()
        .replacingOccurrences(of: "œ", with: "oe")
        .replacingOccurrences(of: "æ", with: "ae")
        .replacingOccurrences(of: "\u{2019}", with: "'")
    return lowered.split(whereSeparator: \.isWhitespace).joined(separator: " ")
}

/// Whether a dish (or a favourite) matches the typed text: the whole folded query is a substring of the
/// folded name. The query is never split into terms, so a multi-food query finds no dish; a blank query
/// matches nothing.
public func dishNameMatches(name: String, query: String) -> Bool {
    let needle = foldDishName(query)
    guard !needle.isEmpty else { return false }
    return foldDishName(name).contains(needle)
}

/// The count shown on each pill.
public struct SearchFilterCounts: Equatable, Sendable {
    public let all: Int
    public let dishes: Int
    public let foods: Int
    public let products: Int

    public init(all: Int, dishes: Int, foods: Int, products: Int) {
        self.all = all
        self.dishes = dishes
        self.foods = foods
        self.products = products
    }

    public func count(_ pill: SearchPill) -> Int {
        switch pill {
        case .all: all
        case .dishes: dishes
        case .foods: foods
        case .products: products
        }
    }
}

/// Tout counts every API result (the phone's matches are a section of it, not part of its count), Mes
/// plats the dishes whose name matches, Aliments and Vendu en magasin the API results by `searchFilter`.
public func searchFilterCounts(query: String, productTypes: [String?], dishNames: [String]) -> SearchFilterCounts {
    let pills = productTypes.map(searchFilter(productType:))
    return SearchFilterCounts(
        all: productTypes.count,
        dishes: dishNames.filter { dishNameMatches(name: $0, query: query) }.count,
        foods: pills.filter { $0 == .foods }.count,
        products: pills.filter { $0 == .products }.count)
}

/// How many products Tout shows before "Voir les N produits ›".
public let toutShownProducts = 2

/// Tout as two sections (T3, website#211): "Aliments" (every result that is not a product, curated foods and
/// results in neither pill, in server order), then "Vendu en magasin" with the first two products, and the N of
/// "Voir les N produits ›", which selects the products pill. An empty section is hidden.
public struct ToutSections<T> {
    public let foods: [T]
    public let products: [T]
    /// The products pill's count when some product is left out of `products`; nil otherwise.
    public let seeAllProducts: Int?
}

public func toutSections<T>(_ results: [T], productType: (T) -> String?) -> ToutSections<T> {
    let isProduct = results.map { searchFilter(productType: productType($0)) == .products }
    let products = zip(results, isProduct).filter(\.1).map(\.0)
    return ToutSections(
        foods: zip(results, isProduct).filter { !$0.1 }.map(\.0),
        products: Array(products.prefix(toutShownProducts)),
        seeAllProducts: products.count > toutShownProducts ? products.count : nil)
}

/// The API results a pill lists: all of them under Tout, the matching ones under Aliments or Vendu en
/// magasin, none under Mes plats (its rows are the phone's dishes).
public func catalogueResults<T>(_ results: [T], pill: SearchPill, productType: (T) -> String?) -> [T] {
    switch pill {
    case .all: results
    case .dishes: []
    case .foods, .products: results.filter { searchFilter(productType: productType($0)) == pill }
    }
}

/// The `limit` the search asks for. The API keeps a fifth of its window for products when curated foods
/// also match, so the default window can leave Vendu en magasin with a handful of rows; with it selected the
/// app asks for the API's maximum, 50, which keeps a fifth at least ten.
public func searchLimit(for pill: SearchPill) -> Int {
    pill == .products ? maximumSearchLimit : maximumSuggestions
}

/// The largest `limit` `GET /ingredients/search` accepts.
public let maximumSearchLimit = 50
