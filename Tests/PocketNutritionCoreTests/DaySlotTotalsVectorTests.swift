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
            energyKcal: VectorCorpus.int(o["energyKcal"]),
            proteinG: VectorCorpus.int(o["proteinG"]),
            carbohydratesG: VectorCorpus.int(o["carbohydratesG"]),
            fatG: VectorCorpus.int(o["fatG"]),
            minimum: Set(o["minimum"] as? [String] ?? []))
    }

    @Test("day-slot-totals")
    func daySlotTotals() throws {
        for c in try cases("day-slot-totals") {
            let meals = try (try #require(c.input["meals"] as? [[String: Any]])).map { m in
                SlotMeal(
                    slot: try #require((m["slot"] as? String).flatMap(MealSlot.init(rawValue:))),
                    energyKcal: VectorCorpus.double(m["energyKcal"]),
                    proteinG: VectorCorpus.double(m["proteinG"]),
                    carbohydratesG: VectorCorpus.double(m["carbohydratesG"]),
                    fatG: VectorCorpus.double(m["fatG"]))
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
            let value = VectorCorpus.int(c.input["value"])
            let lang = try #require(c.input["lang"] as? String)
            let minimum = c.input["minimum"] as? Bool ?? false
            #expect(formatKcal(value, lang: lang, minimum: minimum) == c.expected as? String, "\(c.id): \(c.why)")
        }
    }

    @Test("nutrient-sum")
    func nutrientSumVectors() throws {
        for c in try cases("nutrient-sum") {
            let values = (try #require(c.input["values"] as? [Any])).map { VectorCorpus.double($0) }
            let expected = try #require(c.expected as? [String: Any])
            let result = nutrientSum(values)
            #expect(result.total == VectorCorpus.double(expected["total"]), "\(c.id): \(c.why)")
            #expect(result.minimum == expected["minimum"] as? Bool, "\(c.id): \(c.why)")
        }
    }
}
