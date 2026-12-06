// SPDX-License-Identifier: MPL-2.0

import Testing

import PocketNutritionCore

/// Asserts the Journal's day and slot figures against the `day-slot-totals`, `grouped-number` and `kcal-text` suites.
@Suite("day-slot-totals, grouped-number and kcal-text vectors")
struct DaySlotTotalsVectorTests {

    private func cases(_ name: String) throws -> [VectorCorpus.Case] {
        let suite = try VectorCorpus.load(name)
        #expect(suite.cases.count == (try VectorCorpus.index().suites[name]), "\(name) case count disagrees with index.json")
        #expect(!suite.cases.isEmpty, "the \(name) suite is empty")
        return suite.cases
    }

    private func sums(_ object: [String: Any]?) throws -> Sums {
        let o = try #require(object)
        return Sums(
            meals: try #require(VectorCorpus.int(o["meals"])),
            energyKcal: try #require(VectorCorpus.int(o["energyKcal"])),
            proteinG: try #require(VectorCorpus.int(o["proteinG"])),
            carbohydratesG: try #require(VectorCorpus.int(o["carbohydratesG"])),
            fatG: try #require(VectorCorpus.int(o["fatG"])))
    }

    @Test("day-slot-totals")
    func daySlotTotals() throws {
        for c in try cases("day-slot-totals") {
            let meals = try (try #require(c.input["meals"] as? [[String: Any]])).map { m in
                SlotMeal(
                    slot: try #require((m["slot"] as? String).flatMap(MealSlot.init(rawValue:))),
                    energyKcal: try #require(VectorCorpus.double(m["energyKcal"])),
                    proteinG: try #require(VectorCorpus.double(m["proteinG"])),
                    carbohydratesG: try #require(VectorCorpus.double(m["carbohydratesG"])),
                    fatG: try #require(VectorCorpus.double(m["fatG"])))
            }
            let expected = try #require(c.expected as? [String: Any])
            let slots = try (try #require(expected["slots"] as? [[String: Any]])).map { s in
                SlotSums(
                    slot: try #require((s["slot"] as? String).flatMap(MealSlot.init(rawValue:))), sums: try sums(s))
            }
            let result = daySums(meals)
            #expect(result.slots == slots, "\(c.id): \(c.why)")
            #expect(result.day == (try sums(expected["day"] as? [String: Any])), "\(c.id): \(c.why)")
        }
    }

    @Test("grouped-number")
    func groupedNumber() throws {
        for c in try cases("grouped-number") {
            let value = try #require(VectorCorpus.double(c.input["value"]))
            let lang = try #require(c.input["lang"] as? String)
            #expect(formatGroupedNumber(value, lang: lang) == c.expected as? String, "\(c.id): \(c.why)")
        }
    }

    @Test("kcal-text")
    func kcalText() throws {
        for c in try cases("kcal-text") {
            let value = try #require(VectorCorpus.int(c.input["value"]))
            let lang = try #require(c.input["lang"] as? String)
            #expect(formatKcal(value, lang: lang) == c.expected as? String, "\(c.id): \(c.why)")
        }
    }
}
