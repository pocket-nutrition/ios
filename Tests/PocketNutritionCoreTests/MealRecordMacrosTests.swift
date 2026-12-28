// SPDX-License-Identifier: MPL-2.0

import Foundation
import Testing

import PocketNutritionCore

/// The vault meal record with per-food `macros`, against `Fixtures/meal-record-macros.json`: the same file,
/// byte for byte, as Android's `app/src/test/resources/meal-record/meal-record-macros.json` and the web
/// viewer's `test/fixtures/meal-record-macros.json`, so every client reads and writes one format.
@Suite("meal record with per-food macros")
struct MealRecordMacrosTests {

    private struct Fixture {
        let id: String
        let why: String
        let recordId: String
        let record: Data
        let itemMacros: [[String: Any]?]
        let rewritten: Any?
        let errorVersion: Int?
    }

    private static func fixtures() throws -> [Fixture] {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appendingPathComponent("Fixtures/meal-record-macros.json")
        let root = try #require(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        let cases = try #require(root["cases"] as? [[String: Any]])
        return try cases.map { c in
            Fixture(
                id: try #require(c["id"] as? String),
                why: try #require(c["why"] as? String),
                recordId: try #require(c["recordId"] as? String),
                record: try JSONSerialization.data(withJSONObject: try #require(c["record"])),
                itemMacros: (c["itemMacros"] as? [Any])?.map { $0 as? [String: Any] } ?? [],
                rewritten: c["rewritten"],
                errorVersion: VectorCorpus.int(c["errorVersion"]))
        }
    }

    /// JSON equality with keys in any order and 150 equal to 150.0, which is how the two apps' encoders
    /// differ (sorted keys and shortest numbers on iOS, declaration order on Android). Compared by hand
    /// rather than as NSDictionary, whose number bridging differs on swift-corelibs-foundation (CI).
    private func sameJSON(_ data: Data, _ expected: Any?) throws -> Bool {
        same(try JSONSerialization.jsonObject(with: data), try #require(expected))
    }

    private func same(_ a: Any, _ b: Any) -> Bool {
        if let a = a as? String { return a == b as? String }
        if let a = a as? [String: Any] {
            guard let b = b as? [String: Any], Set(a.keys) == Set(b.keys) else { return false }
            return a.allSatisfy { key, value in b[key].map { same(value, $0) } ?? false }
        }
        if let a = a as? [Any] {
            guard let b = b as? [Any], a.count == b.count else { return false }
            return zip(a, b).allSatisfy { same($0, $1) }
        }
        if a is NSNull || b is NSNull { return a is NSNull && b is NSNull }
        // Within a part in 10¹²: swift-corelibs-foundation's JSONSerialization (CI, Linux) can read the
        // fixture's last digit one ulp off, where JSONDecoder and Apple's Foundation read it exactly.
        if let x = VectorCorpus.double(a), let y = VectorCorpus.double(b) {
            return x == y || abs(x - y) <= 1e-12 * max(abs(x), abs(y))
        }
        if let x = a as? Bool, let y = b as? Bool { return x == y }
        return false
    }

    private func macros(_ totals: MealRecordPayload.Totals?) -> [String: Double]? {
        totals.map {
            ["energy_kcal": $0.energyKcal, "protein_g": $0.proteinG,
             "carbohydrates_g": $0.carbohydratesG, "fat_g": $0.fatG].compactMapValues { $0 }
        }
    }

    @Test("the shared fixture covers v2 without and with per-food macros, a legacy v3, and a newer version")
    func fixtureShape() throws {
        #expect(try Self.fixtures().map(\.id) == [
            "v2-without-macros", "v2-with-macros", "v3-legacy-read", "v4-is-left-alone",
        ])
    }

    @Test("each readable record decodes with the expected per-food macros and is rewritten as v2")
    func decodeAndRewrite() throws {
        for f in try Self.fixtures() where f.errorVersion == nil {
            let meal = try decodeMealRecord(f.record, expectedId: f.recordId)
            #expect(meal.items.count == f.itemMacros.count, "\(f.id)")
            for (item, expected) in zip(meal.items, f.itemMacros) {
                let actual: Any = macros(item.macros).map { $0 as Any } ?? NSNull()
                let wanted: Any = expected.map { $0 as Any } ?? NSNull()
                #expect(same(actual, wanted), "\(f.id): \(item.label) — \(f.why)")
            }
            let written = try encodeMealRecord(meal)
            #expect(try sameJSON(written, f.rewritten), "\(f.id): \(String(decoding: written, as: UTF8.self))")
            let reread = try decodeMealRecord(written, expectedId: f.recordId)
            #expect(reread.version == 2 && reread == { var m = meal; m.version = 2; return m }(), "\(f.id): round trip")
        }
    }

    @Test("a record from a newer version is refused, not rewritten")
    func newerVersion() throws {
        for f in try Self.fixtures() {
            guard let version = f.errorVersion else { continue }
            #expect(throws: MealRecordError.unsupportedVersion(version)) {
                try decodeMealRecord(f.record, expectedId: f.recordId)
            }
        }
    }

    @Test("a new payload is written at version 2, and its per-food macros survive the round trip")
    func newPayload() throws {
        let item = MealRecordPayload.Item(
            id: "i", ingredientId: "rice", label: "riz", quantityG: 150, cookingMethod: "boiled",
            measuredState: "cooked",
            macros: .init(energyKcal: 235.5, proteinG: 4.7, carbohydratesG: 54, fatG: 0.7))
        let meal = MealRecordPayload(
            id: "m", savedAt: 1, updatedAt: 2, items: [item],
            totals: .init(energyKcal: 235.5, proteinG: 4.7, carbohydratesG: 54, fatG: 0.7))
        let data = try encodeMealRecord(meal)
        let json = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(json["v"] as? Int == 2)
        #expect(try decodeMealRecord(data, expectedId: "m").items.first?.macros?.energyKcal == 235.5)
        #expect(json["pending"] == nil)
    }

    @Test("the local pending mark stays v2, is written only as true and survives the round trip")
    func pendingMark() throws {
        var meal = MealRecordPayload(
            id: "m", savedAt: 1, updatedAt: 2, items: [], totals: .zero, slot: "lunch", nutrients: nil, pending: true)
        let data = try encodeMealRecord(meal)
        let json = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(json["v"] as? Int == 2 && json["pending"] as? Bool == true)
        #expect(try decodeMealRecord(data, expectedId: "m").isPending)
        meal.pending = nil
        let plain = try #require(JSONSerialization.jsonObject(with: try encodeMealRecord(meal)) as? [String: Any])
        #expect(plain["pending"] == nil)
    }

    @Test("a multi-food record from before one record per food stays editable and deletable")
    func olderRecordStaysEditable() throws {
        let fixture = try #require(try Self.fixtures().first { $0.id == "v2-with-macros" })
        let meal = try decodeMealRecord(fixture.record, expectedId: fixture.recordId)
        #expect(!meal.isPending)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        #expect(slotFoods([meal], slot: .lunch, calendar: calendar).count == 4)

        var rice = meal.items[1]
        rice.quantityG = 200
        let edit = try #require(editingFood(rice, in: meal, now: 2e9, newMealId: "split", calendar: calendar))
        #expect(edit.isExact && edit.upserts.map(\.id) == [meal.id, "split"])
        #expect(edit.upserts[0].items.count == 3)
        #expect(edit.upserts[1].items.map(\.quantityG) == [200])
        for record in edit.upserts {
            let data = try encodeMealRecord(record)
            #expect(try decodeMealRecord(data, expectedId: record.id) == record)
        }

        let delete = try #require(removingFood(meal.items[1].id, from: meal, now: 2e9))
        #expect(delete.isExact && delete.upserts[0].items.count == 3)
        let before = try #require(meal.totals.energyKcal)
        let after = try #require(delete.upserts[0].totals.energyKcal)
        #expect(abs(after - (before - 235.50133361515145)) < 1e-9)
    }
}
