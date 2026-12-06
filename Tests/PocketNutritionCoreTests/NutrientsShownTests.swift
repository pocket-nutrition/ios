// SPDX-License-Identifier: MPL-2.0

import Foundation
import Testing

import PocketNutritionCore

/// "Nutriments affichés": one ordered list, the targets' watch list when targets are on, the person's own list
/// when they are off. Android asserts the same cases in `NutrientsShownTest`.
@Suite("Nutrients shown")
struct NutrientsShownTests {

    private let standard = ["energyKcal", "proteinG", "carbohydratesG", "fatG", "fiberG", "sugarsG"]

    @Test("the default is the three macros, with nothing stored")
    func defaultList() {
        let shown = NutrientsShown(targetsOn: false, watchKeys: standard, ownKeys: nil)
        #expect(shown.chosen == ["proteinG", "carbohydratesG", "fatG"])
        #expect(shown.isDefault)
        #expect(!shown.others.contains("energyKcal"))
        #expect(shown.others.count == NutrientsShown.catalogue.count - 3)
    }

    @Test("ticking appends, unticking removes, and the others keep the catalogue's order")
    func toggle() {
        let shown = NutrientsShown(targetsOn: false, watchKeys: standard, ownKeys: nil)
            .toggling("ironMg").toggling("fiberG").toggling("carbohydratesG")
        #expect(shown.chosen == ["proteinG", "fatG", "ironMg", "fiberG"])
        #expect(shown.ownKeys == ["proteinG", "fatG", "ironMg", "fiberG"])
        #expect(shown.others.first == "carbohydratesG")
    }

    @Test("reordering moves one nutrient and stops at either end")
    func reorder() {
        let shown = NutrientsShown(targetsOn: false, watchKeys: standard, ownKeys: ["proteinG", "carbohydratesG", "fatG", "ironMg"])
        #expect(shown.moving("ironMg", by: -1).chosen == ["proteinG", "carbohydratesG", "ironMg", "fatG"])
        #expect(shown.moving("proteinG", by: 1).chosen == ["carbohydratesG", "proteinG", "fatG", "ironMg"])
        #expect(shown.moving("proteinG", by: -1) == shown)
        #expect(shown.moving("ironMg", by: 1) == shown)
        #expect(shown.moving("zincMg", by: -1) == shown)
    }

    @Test("a drag moves the rows before the destination, as a list does")
    func dragMove() {
        let rows = ["a", "b", "c", "d", "e"]
        #expect(moving(rows, fromOffsets: IndexSet(integer: 4), toOffset: 1) == ["a", "e", "b", "c", "d"])
        #expect(moving(rows, fromOffsets: IndexSet(integer: 0), toOffset: 5) == ["b", "c", "d", "e", "a"])
        #expect(moving(rows, fromOffsets: IndexSet(integer: 1), toOffset: 3) == ["a", "c", "b", "d", "e"])
        #expect(moving(rows, fromOffsets: IndexSet(integer: 2), toOffset: 2) == rows)
    }

    @Test("Par défaut goes back to the three macros")
    func reset() {
        let shown = NutrientsShown(targetsOn: false, watchKeys: standard, ownKeys: ["ironMg", "zincMg", "fatG", "sodiumMg"])
        #expect(!shown.isDefault)
        let reset = shown.resetting()
        #expect(reset.chosen == NutrientsShown.defaultKeys)
        #expect(reset.isDefault)
    }

    @Test("with targets on, the list is the watch list, and editing it edits the watch list, energy kept")
    func targetsOnSharesTheWatchList() {
        let shown = NutrientsShown(targetsOn: true, watchKeys: standard, ownKeys: ["ironMg"])
        #expect(shown.chosen == ["proteinG", "carbohydratesG", "fatG", "fiberG", "sugarsG"])
        let edited = shown.toggling("sugarsG").moving("fiberG", by: -3)
        #expect(edited.chosen == ["fiberG", "proteinG", "carbohydratesG", "fatG"])
        #expect(edited.watchKeys == ["energyKcal", "fiberG", "proteinG", "carbohydratesG", "fatG"])
        #expect(edited.ownKeys == ["ironMg"], "the own list is not touched with targets on")
        #expect(edited.resetting().watchKeys == ["energyKcal", "proteinG", "carbohydratesG", "fatG"])
    }

    @Test("with targets off, the own list is edited and the watch list is not")
    func targetsOffKeepsItsOwnList() {
        let shown = NutrientsShown(targetsOn: false, watchKeys: standard, ownKeys: nil).toggling("calciumMg")
        #expect(shown.watchKeys == standard)
        #expect(shown.ownKeys == ["proteinG", "carbohydratesG", "fatG", "calciumMg"])
        // Turning targets on shows the watch list; turning them off again shows the own list, unchanged.
        let on = NutrientsShown(targetsOn: true, watchKeys: shown.watchKeys, ownKeys: shown.ownKeys)
        #expect(on.chosen == ["proteinG", "carbohydratesG", "fatG", "fiberG", "sugarsG"])
        let off = NutrientsShown(targetsOn: false, watchKeys: on.watchKeys, ownKeys: on.ownKeys)
        #expect(off.chosen == ["proteinG", "carbohydratesG", "fatG", "calciumMg"])
    }

    @Test("an existing watch list is kept as it is: read without a write, custom order and energy place kept")
    func existingWatchListMigration() {
        let kidney = ["energyKcal", "proteinG", "potassiumMg", "phosphorusMg", "sodiumMg"]
        let shown = NutrientsShown(targetsOn: true, watchKeys: kidney, ownKeys: nil)
        #expect(shown.chosen == ["proteinG", "potassiumMg", "phosphorusMg", "sodiumMg"])
        #expect(shown.choosing(shown.chosen).watchKeys == kidney, "choosing the same list writes the same watch list")
        // Energy moved by hand to the middle stays there; a watch list without energy gets none.
        let custom = ["proteinG", "energyKcal", "fiberG"]
        #expect(NutrientsShown(targetsOn: true, watchKeys: custom, ownKeys: nil).toggling("ironMg").watchKeys
                == ["proteinG", "energyKcal", "fiberG", "ironMg"])
        #expect(NutrientsShown(targetsOn: true, watchKeys: ["fiberG"], ownKeys: nil).toggling("ironMg").watchKeys
                == ["fiberG", "ironMg"])
    }

    @Test("unknown keys, energy and repeats are dropped")
    func clean() {
        #expect(NutrientsShown.clean(["energyKcal", "ironMg", "nope", "ironMg", "fatG"]) == ["ironMg", "fatG"])
    }

    @Test("the own list round-trips through its file; missing or unreadable reads as never changed")
    func file() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = NutrientsShownFile(url: directory.appendingPathComponent("nutrients-shown.json"))
        #expect(file.load() == nil)
        try file.save(["ironMg", "proteinG"])
        #expect(file.load() == ["ironMg", "proteinG"])
        try Data("not json".utf8).write(to: file.url)
        #expect(file.load() == nil)
        try Data(#"{"version":1,"keys":["zincMg","energyKcal","unknown"]}"#.utf8).write(to: file.url)
        #expect(file.load() == ["zincMg"])
    }
}
