// SPDX-License-Identifier: MPL-2.0

import Testing

import PocketNutritionCore

/// The add screen's pills against the `search-filter`, `dish-name-match`, `search-filter-counts` and
/// `tout-sections` suites. Android asserts the same suites in `SearchFilterVectorTest`.
@Suite("search-filter, dish-name-match, search-filter-counts and tout-sections vectors")
struct SearchFilterVectorTests {

    private func cases(_ name: String) throws -> [VectorCorpus.Case] {
        let suite = try VectorCorpus.load(name)
        #expect(suite.cases.count == (try VectorCorpus.index().suites[name]), "\(name) case count disagrees with index.json")
        #expect(!suite.cases.isEmpty, "the \(name) suite is empty")
        return suite.cases
    }

    @Test("search-filter")
    func searchFilterVectors() throws {
        for c in try cases("search-filter") {
            let result = searchFilter(productType: c.input["productType"] as? String)
            #expect(result?.rawValue == c.expected as? String, "\(c.id): \(c.why)")
        }
    }

    @Test("dish-name-match")
    func dishNameMatchVectors() throws {
        for c in try cases("dish-name-match") {
            let result = dishNameMatches(
                name: try #require(c.input["name"] as? String), query: try #require(c.input["query"] as? String))
            #expect(result == (c.expected as? Bool), "\(c.id): \(c.why)")
        }
    }

    @Test("search-filter-counts")
    func searchFilterCountsVectors() throws {
        for c in try cases("search-filter-counts") {
            let results = try #require(c.input["results"] as? [[String: Any]])
            let dishes = try #require(c.input["dishes"] as? [[String: Any]])
            let counts = searchFilterCounts(
                query: try #require(c.input["query"] as? String),
                productTypes: results.map { $0["productType"] as? String },
                dishNames: dishes.compactMap { $0["name"] as? String })
            let expected = try #require(c.expected as? [String: Any])
            #expect(counts.all == VectorCorpus.int(expected["all"]), "\(c.id): \(c.why)")
            #expect(counts.dishes == VectorCorpus.int(expected["dishes"]), "\(c.id): \(c.why)")
            #expect(counts.foods == VectorCorpus.int(expected["foods"]), "\(c.id): \(c.why)")
            #expect(counts.products == VectorCorpus.int(expected["products"]), "\(c.id): \(c.why)")
        }
    }

    @Test("tout-sections")
    func toutSectionsVectors() throws {
        for c in try cases("tout-sections") {
            let results = try #require(c.input["results"] as? [[String: Any]])
            let rows = results.map { (id: $0["id"] as? String ?? "", productType: $0["productType"] as? String) }
            let sections = toutSections(rows) { $0.productType }
            let expected = try #require(c.expected as? [String: Any])
            #expect(sections.foods.map(\.id) == (expected["foods"] as? [String]), "\(c.id): \(c.why)")
            #expect(sections.products.map(\.id) == (expected["products"] as? [String]), "\(c.id): \(c.why)")
            // null decodes as NSNull, which `int` reads as nil.
            #expect(sections.seeAllProducts == VectorCorpus.int(expected["seeAllProducts"]), "\(c.id): \(c.why)")
        }
    }

    @Test("the pills read Tout, Aliments, Vendu en magasin, Mes plats (website#211)")
    func pillOrder() {
        #expect(SearchPill.allCases == [.all, .foods, .products, .dishes])
    }

    @Test("each pill lists its own results, and Mes plats none of the catalogue")
    func catalogueResultsByPill() {
        let types: [String?] = ["ingredient", "off_product", "recipe", nil, "menu_item"]
        #expect(catalogueResults(types, pill: .all) { $0 }.count == 5)
        #expect(catalogueResults(types, pill: .foods) { $0 } == ["ingredient", "recipe"])
        #expect(catalogueResults(types, pill: .products) { $0 } == ["off_product"])
        #expect(catalogueResults(types, pill: .dishes) { $0 }.isEmpty)
    }

    @Test("Produits asks the API for its largest window, every other pill for the usual one")
    func limitByPill() {
        #expect(searchLimit(for: .products) == 50)
        for pill in [SearchPill.all, .foods, .dishes] { #expect(searchLimit(for: pill) == 30) }
    }
}
