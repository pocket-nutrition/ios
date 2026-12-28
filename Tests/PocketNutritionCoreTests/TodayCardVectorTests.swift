// SPDX-License-Identifier: MPL-2.0

import Testing

import PocketNutritionCore

/// Asserts Aujourd'hui's key figure and the "Bilan du jour" lines against the `kcal-figure`,
/// `salt-from-sodium`, `nutrient-line` and `card-lines` suites. Android asserts the same suites.
@Suite("kcal-figure, salt-from-sodium, nutrient-line and card-lines vectors")
struct TodayCardVectorTests {

    private func cases(_ name: String) throws -> [VectorCorpus.Case] {
        let suite = try VectorCorpus.load(name)
        #expect(suite.cases.count == (try VectorCorpus.index().suites[name]), "\(name) case count disagrees with index.json")
        #expect(!suite.cases.isEmpty, "the \(name) suite is empty")
        return suite.cases
    }

    @Test("kcal-figure")
    func kcalFigureVectors() throws {
        for c in try cases("kcal-figure") {
            let result = kcalFigure(
                consumedKcal: try #require(VectorCorpus.double(c.input["consumedKcal"])),
                targetKcal: VectorCorpus.double(c.input["targetKcal"]))
            let expected = try #require(c.expected as? [String: Any])
            #expect(result.kind.rawValue == expected["kind"] as? String, "\(c.id): \(c.why)")
            #expect(result.kcal == VectorCorpus.int(expected["kcal"]), "\(c.id): \(c.why)")
            #expect(result.consumedKcal == VectorCorpus.int(expected["consumedKcal"]), "\(c.id): \(c.why)")
            #expect(result.targetKcal == VectorCorpus.int(expected["targetKcal"]), "\(c.id): \(c.why)")
        }
    }

    @Test("salt-from-sodium")
    func saltFromSodiumVectors() throws {
        for c in try cases("salt-from-sodium") {
            let result = saltFromSodium(VectorCorpus.double(c.input["sodiumMg"]))
            #expect(result == VectorCorpus.double(c.expected), "\(c.id): \(c.why)")
        }
    }

    @Test("nutrient-line")
    func nutrientLineVectors() throws {
        for c in try cases("nutrient-line") {
            let target = (c.input["target"] as? [String: Any]).map {
                LineTarget(min: VectorCorpus.double($0["min"]), max: VectorCorpus.double($0["max"]))
            }
            let result = nutrientLine(
                lang: try #require(c.input["lang"] as? String),
                nutrientKey: try #require(c.input["nutrientKey"] as? String),
                total: VectorCorpus.double(c.input["total"]), minimum: c.input["minimum"] as? Bool ?? false, target: target)
            let expected = try #require(c.expected as? [String: Any])
            #expect(result.text == expected["text"] as? String, "\(c.id): \(c.why)")
            #expect(result.bar == expected["bar"] as? Bool, "\(c.id): \(c.why)")
            #expect(result.limit == expected["limit"] as? Bool, "\(c.id): \(c.why)")
        }
    }

    @Test("card-lines")
    func cardLinesVectors() throws {
        for c in try cases("card-lines") {
            let result = cardLines(
                try #require(c.input["chosen"] as? [String]), lang: try #require(c.input["lang"] as? String))
            let expected = try #require(c.expected as? [String: Any])
            #expect(result.layout.rawValue == expected["layout"] as? String, "\(c.id): \(c.why)")
            #expect(result.shown == expected["shown"] as? [String], "\(c.id): \(c.why)")
            #expect(result.hidden == VectorCorpus.int(expected["hidden"]), "\(c.id): \(c.why)")
            #expect(result.more == expected["more"] as? String, "\(c.id): \(c.why)")
        }
    }

    @Test("the ring stays full past the target and is absent without one")
    func ringFraction() {
        #expect(kcalFigure(consumedKcal: 1215, targetKcal: 2100).ringFraction == 1215.0 / 2100.0)
        #expect(kcalFigure(consumedKcal: 2220, targetKcal: 2100).ringFraction == 1)
        #expect(kcalFigure(consumedKcal: 0, targetKcal: 2100).ringFraction == 0)
        #expect(kcalFigure(consumedKcal: 1215, targetKcal: nil).ringFraction == nil)
    }
}
