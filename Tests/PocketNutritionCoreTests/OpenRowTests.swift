// SPDX-License-Identifier: MPL-2.0

import Foundation
import Testing

import PocketNutritionCore

/// The meal builder's open row: one at a time, closed by "OK", by its header or by opening another.
/// Android's `OpenRowTest` runs the same cases.
@Suite("open row")
struct OpenRowTests {

    @Test("a closed row opens on a header tap")
    func opens() {
        #expect(OpenRow.toggle(nil, tapped: "rice") == "rice")
    }

    @Test("opening another row closes the open one")
    func oneAtATime() {
        let openId = OpenRow.toggle(OpenRow.toggle(nil, tapped: "rice"), tapped: "salmon")
        #expect(openId == "salmon")
    }

    @Test("a header tap on the open row closes it")
    func headerCloses() {
        #expect(OpenRow.toggle("rice", tapped: "rice") == nil)
    }

    @Test("OK closes the open row")
    func confirmCloses() {
        #expect(OpenRow.confirm("rice") == nil)
        #expect(OpenRow.confirm(nil) == nil)
    }

    @Test("OK keeps the values set in the row")
    func confirmKeepsValues() {
        var weights = ["rice": 150.0, "salmon": 130.0]
        var openId = OpenRow.toggle(nil, tapped: "rice")
        weights["rice"] = 75
        openId = OpenRow.confirm(openId)
        #expect(openId == nil)
        #expect(weights == ["rice": 75, "salmon": 130])
    }

    @Test("removing the open row leaves nothing open, removing another keeps it open")
    func remove() {
        #expect(OpenRow.remove("rice", removed: "rice") == nil)
        #expect(OpenRow.remove("rice", removed: "salmon") == "rice")
        #expect(OpenRow.remove(nil, removed: "salmon") == nil)
    }
}
