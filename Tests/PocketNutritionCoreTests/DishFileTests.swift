// SPDX-License-Identifier: MPL-2.0

import Foundation
import Testing

import PocketNutritionCore

/// The shared dish file (meal-logging step 7) against the `dish-file`, `dish-file-duplicate`,
/// `dish-file-export` and `dish-file-round-trip` suites, every case, plus the import into a store that
/// already has dishes and favourites. Android's `DishFileTest` runs the same cases.
@Suite("dish file")
struct DishFileTests {

    // MARK: - The four suites

    @Test("dish-file: every case, the 7 samples among them")
    func importVectors() throws {
        let cases = try DishFileCorpus.cases("dish-file")
        #expect(Set(cases.map(\.id)) == Self.importIds)
        #expect(cases.filter { $0.id.hasPrefix("sample-") }.count == 7)
        for c in cases {
            let input = c.input
            let data: Data
            if let text = input["text"]?.string {
                data = Data(text.utf8)
            } else {
                data = try JSONEncoder().encode(try #require(input["file"]))
            }
            let catalogue = (input["catalogue"]?.object ?? [:]).compactMapValues(\.string)
            let existing = (input["existingDishes"]?.array ?? []).map(Self.dish)
            let keys = (input["existingFavouriteKeys"]?.array ?? []).compactMap(\.string)

            let actual: TestJSON
            switch readDishFile(data) {
            case .failure(let reason):
                actual = .object(["status": .string("refused"), "reason": .string(reason.rawValue)])
            case .success(let file):
                let imported = importDishFile(
                    file, catalogue: catalogue, existingDishes: existing, existingFavouriteKeys: keys)
                actual = .object([
                    "status": .string("ok"),
                    "dishes": .array(imported.dishes.map(Self.json)),
                    "favourites": .array(imported.favourites.map(Self.json)),
                ])
            }
            #expect(actual == c.expected, "\(c.id): \(c.why)")
        }
    }

    @Test("dish-file-duplicate: every case")
    func duplicateVectors() throws {
        let cases = try DishFileCorpus.cases("dish-file-duplicate")
        #expect(Set(cases.map(\.id)) == Self.duplicateIds)
        for c in cases {
            let a = Self.dish(try #require(c.input["a"]))
            let b = Self.dish(try #require(c.input["b"]))
            #expect(.bool(isSameDish(a, b)) == c.expected, "\(c.id): \(c.why)")
            #expect(isSameDish(b, a) == isSameDish(a, b), "\(c.id): the rule is symmetric")
        }
    }

    @Test("dish-file-export: every case, from the phone's own dishes and favourites")
    func exportVectors() throws {
        let cases = try DishFileCorpus.cases("dish-file-export")
        #expect(Set(cases.map(\.id)) == ["mockup-phone", "dish-without-food-left-out", "name-trimmed", "empty-store"])
        for c in cases {
            let (dishes, favourites) = try Self.store(try #require(c.input["store"]))
            let exportedAt = try Self.date(try #require(c.input["exportedAt"]?.string))
            let data = encodeDishFile(exportDishFile(dishes: dishes, favourites: favourites, exportedAt: exportedAt))
            #expect(!data.starts(with: [0xEF, 0xBB, 0xBF]), "\(c.id): no byte order mark")
            let written = try JSONDecoder().decode(TestJSON.self, from: data)
            #expect(written == c.expected, "\(c.id): \(c.why)")
        }
    }

    @Test("dish-file-round-trip: export, then import into an empty store, gives the same store")
    func roundTripVectors() throws {
        let cases = try DishFileCorpus.cases("dish-file-round-trip")
        #expect(Set(cases.map(\.id)) == [
            "mockup-phone", "decimals-units-and-text", "dish-without-food-dropped", "empty-store-is-refused-as-empty",
        ])
        for c in cases {
            let (dishes, favourites) = try Self.store(try #require(c.input["store"]))
            let exportedAt = try Self.date(try #require(c.input["exportedAt"]?.string))
            let data = encodeDishFile(exportDishFile(dishes: dishes, favourites: favourites, exportedAt: exportedAt))
            var catalogue: [String: String] = [:]
            for item in dishes.flatMap(\.items) { if let id = item.ingredientId { catalogue[id] = item.label } }
            for food in favourites.favourites { catalogue[food.ingredientId] = food.label }

            let actual: TestJSON
            switch readDishFile(data) {
            case .failure(let reason):
                actual = .string(reason.rawValue)
            case .success(let file):
                let imported = importDishFile(file, catalogue: catalogue, existingDishes: [], existingFavouriteKeys: [])
                let store = applyDishImport(
                    dishes: imported.dishes, favourites: imported.favourites, to: [],
                    favourites: FavouritesState(pinned: [], favourites: []), now: exportedAt)
                actual = Self.storeJSON(store.dishes, store.favourites)
            }
            #expect(actual == c.expected, "\(c.id): \(c.why)")
        }
    }

    // MARK: - Into a phone that already has dishes and favourites

    @Test("import into a store with dishes and favourites: appends, pins, skips what is already there")
    func importIntoExistingStore() throws {
        let now = Date(timeIntervalSince1970: 1_796_000_000)
        let porridge = Dish.new(
            name: "Porridge du matin", servings: 1,
            items: [
                DishItem(ingredientId: "rolled_oat", label: "Flocons d’avoine", quantity: 50, unit: "g",
                         cookingMethod: "boiled", measuredState: "raw"),
                DishItem(ingredientId: "semi_skimmed_milk", label: "Lait demi-écrémé", quantity: 200, unit: "ml",
                         cookingMethod: "boiled", measuredState: "raw"),
                DishItem(ingredientId: "banana", label: "Banane", quantity: 120, unit: "g",
                         cookingMethod: "raw", measuredState: "raw"),
            ],
            now: now, kcalTotal: NutrientSum(total: 382, minimum: false))
        let yoghurt = FavouriteFood(
            ingredientId: "plain_yogurt", label: "Yaourt nature", quantity: 125, unit: "g", cookingMethod: "raw",
            measuredState: "raw")
        let state = FavouritesState(
            pinned: [dishFavouriteKey(porridge.id), yoghurt.key, "food:old_pin|raw|raw"], favourites: [yoghurt])

        let sample = try DishFileCorpus.cases("dish-file").first { $0.id == "sample-mes-plats-2026-12-02" }
        let text = try #require(sample?.input["text"]?.string)
        let file = try readDishFile(Data(text.utf8)).get()
        // The catalogue of the receiving phone no longer knows "onion": that food falls back to its label.
        var catalogue = (sample?.input["catalogue"]?.object ?? [:]).compactMapValues(\.string)
        catalogue["onion"] = nil
        let imported = importDishFile(
            file, catalogue: catalogue,
            existingDishes: [DishFileDish(porridge, favourite: true)], existingFavouriteKeys: state.pinned)

        #expect(imported.dishes.map(\.name) == ["Chili sin carne", "Taboulé", "Porridge du matin"])
        #expect(imported.dishes.map(\.alreadyHere) == [false, false, true])
        #expect(imported.favourites.map(\.alreadyHere) == [true, false, false, false])

        // The sheet's default: every dish not already here.
        let ticked = imported.dishes.filter { !$0.alreadyHere }
        let result = applyDishImport(
            dishes: ticked, favourites: imported.favourites, to: [porridge], favourites: state, now: now)

        #expect(result.dishes.count == 3)
        #expect(result.dishes[0] == porridge, "the dishes already there are untouched")
        let chili = result.dishes[1], taboule = result.dishes[2]
        #expect([chili.name, taboule.name] == ["Chili sin carne", "Taboulé"])
        #expect(Set(result.dishes.map(\.id)).count == 3, "new ids")
        #expect(chili.useCount == 0 && chili.lastUsedAt == nil && chili.createdAt == now)
        #expect(chili.kcalPerPortion == nil, "kcal come from the API after import")
        #expect(chili.servings == 4)

        let onion = try #require(chili.items.first { $0.label == "Oignon" })
        #expect(onion.ingredientId == nil && onion.toCheck, "an unknown id falls back to its label, flagged")
        #expect(chili.items.filter(\.toCheck).count == 1)
        let lemon = try #require(taboule.items.first { $0.label == "Jus de citron" })
        #expect(lemon.ingredientId == nil && !lemon.toCheck, "a label-only food is not flagged")
        #expect(lemon.unit == "ml" && lemon.quantity == 30, "a millilitre food keeps its unit")
        #expect(lemon.row(id: "r").unit == "ml")

        // Favourites: appended in the file's order after the phone's, the yoghurt not starred twice (nor
        // unstarred), the bare pin kept.
        #expect(result.favourites.pinned == [
            dishFavouriteKey(porridge.id), yoghurt.key, "food:old_pin|raw|raw",
            "food:apple|raw|raw", "food:almond|raw|raw", "food:egg|boiled|cooked",
        ])
        #expect(result.favourites.starredFoods.map(\.label) == ["Yaourt nature", "Pomme", "Amandes", "Œuf"])
        #expect(result.favourites.starredFoods.allSatisfy { $0.portion == nil })
    }

    @Test("a starred dish in the file is pinned under its new id; a favourite without an id is skipped")
    func dishStarAndIdlessFavourite() throws {
        let now = Date(timeIntervalSince1970: 1_796_000_000)
        let soup = DishFileDish(
            name: "Soupe", servings: 2, favourite: true,
            ingredients: [DishFileFood(ingredientId: "carrot", label: "Carotte", quantity: 300, unit: "g",
                                       cookingMethod: "boiled", measuredState: "raw")])
        let bread = DishFileFood(
            ingredientId: nil, label: "Pain aux céréales", quantity: 40, unit: "g", cookingMethod: "raw",
            measuredState: "raw")
        let rice = DishFileFood(
            ingredientId: "rice", label: "Riz", quantity: 180, unit: "g", cookingMethod: "boiled",
            measuredState: "cooked")
        let file = DishFile(exportedAt: nil, dishes: [soup], favourites: [bread, rice, rice])
        let imported = importDishFile(
            file, catalogue: ["carrot": "carotte", "rice": "riz"], existingDishes: [], existingFavouriteKeys: [])
        let result = applyDishImport(
            dishes: imported.dishes, favourites: imported.favourites, to: [],
            favourites: FavouritesState(pinned: [], favourites: []), now: now)
        let dish = try #require(result.dishes.first)
        #expect(result.favourites.pinned == [dishFavouriteKey(dish.id), "food:rice|boiled|cooked"],
                "the same favourite twice in a file is starred once")
    }

    // MARK: - The "À vérifier" flag, the row id and the unit

    @Test("À vérifier survives the shortcuts file and edits of the same food, not a replaced one")
    func toCheckFlag() throws {
        let flagged = DishItem(
            ingredientId: nil, label: "Oignon", quantity: 150, unit: "g", cookingMethod: "fried",
            measuredState: "raw", toCheck: true)
        let plain = DishItem(
            ingredientId: "tomato", label: "Tomate", quantity: 200, unit: "g", cookingMethod: "raw",
            measuredState: "raw")
        let encoder = JSONEncoder()
        let flaggedJSON = try JSONDecoder().decode(TestJSON.self, from: encoder.encode(flagged))
        let plainJSON = try JSONDecoder().decode(TestJSON.self, from: encoder.encode(plain))
        #expect(flaggedJSON["toCheck"] == .bool(true))
        #expect(plainJSON["toCheck"] == nil, "written only when true")
        #expect(try JSONDecoder().decode(DishItem.self, from: encoder.encode(flagged)) == flagged)

        let now = Date(timeIntervalSince1970: 1_796_000_000)
        let dish = Dish.new(name: "Chili", servings: 4, items: [flagged, plain], now: now)
        // The add screen's rows come back without the flag.
        var reweighed = flagged
        reweighed.toCheck = false
        reweighed.quantity = 200
        let edited = dish.withItems([reweighed, plain], now: now)
        #expect(edited.items[0].toCheck, "the same food, re-weighed, is still to check")
        var replaced = reweighed
        replaced.ingredientId = "onion"
        replaced.label = "oignon"
        #expect(!dish.withItems([replaced, plain], now: now).items[0].toCheck, "a food picked again is not")
    }

    @Test("a row of a food without an id sends no id, and keeps its own unit")
    func labelOnlyRow() {
        let lemon = DishItem(
            ingredientId: nil, label: "Jus de citron", quantity: 30, unit: "ml", cookingMethod: "raw",
            measuredState: "raw")
        let row = lemon.row(id: "row-1")
        #expect(row.catalogueId == nil)
        #expect(row.unit == "ml")
        let oats = DishItem(
            ingredientId: "rolled_oat", label: "Flocons", quantity: 50, unit: "g", cookingMethod: "boiled",
            measuredState: "raw")
        #expect(oats.row(id: "row-2").catalogueId == "rolled_oat")
    }

    @Test("Récents show a millilitre food in millilitres")
    func recentQuantity() {
        #expect(recentQuantityText(200, portionUnit: "ml") == "200 mL")
        #expect(recentQuantityText(100, portionUnit: "ML") == "100 mL")
        #expect(recentQuantityText(112.5, portionUnit: "g") == "113 g")
        #expect(recentQuantityText(125, portionUnit: nil) == "125 g")
    }

    @Test("the file name carries the day as YYYY-MM-DD, and the export date is UTC to the second")
    func fileNameAndTimestamp() throws {
        let paris = try #require(TimeZone(identifier: "Europe/Paris"))
        // 2 December 2026, 23:30 UTC, already the 3rd in Paris.
        let date = Date(timeIntervalSince1970: 1_796_254_200)
        #expect(dishFileName(date: date, timeZone: paris) { "Mes plats \($0).pndishes" }
                == "Mes plats 2026-12-03.pndishes")
        #expect(dishFileTimestamp(date) == "2026-12-02T23:30:00Z")
        #expect(dishFileExtension == "pndishes")
        #expect(dishFileMediaType == "application/vnd.pocketnutrition.dishes+json")
    }

    @Test("a bare favourite pin, with no portion, is not exported")
    func barePinNotExported() {
        let apple = FavouriteFood(
            ingredientId: "apple", label: "Pomme", quantity: 150, unit: "g", cookingMethod: "raw", measuredState: "raw")
        let state = FavouritesState(pinned: ["food:gone|raw|raw", apple.key], favourites: [apple])
        let file = exportDishFile(dishes: [], favourites: state, exportedAt: Date(timeIntervalSince1970: 0))
        #expect(file.favourites.map(\.ingredientId) == ["apple"])
    }

    // MARK: - Ids each suite must hold

    static let importIds: Set<String> = [
        "sample-mes-plats-2026-12-02", "sample-invalid-truncated", "sample-invalid-format", "sample-newer-version",
        "sample-empty", "sample-invalid-no-food-identity", "sample-future-fields",
        "unknown-id-falls-back-to-label", "unknown-id-without-label-is-unresolved",
        "known-id-without-label-takes-the-catalogue-name", "known-id-keeps-the-file-label",
        "label-only-is-not-flagged", "favourite-without-id-has-no-key", "favourite-key-includes-cooking-and-state",
        "duplicate-ignores-case-and-food-order", "same-name-other-quantity-is-new", "byte-order-mark-is-skipped",
        "null-optionals-are-absent", "missing-favourites-is-no-favourite", "favourites-only-is-not-empty",
        "favourite-star-is-read", "name-is-trimmed", "unknown-cooking-method-is-kept",
        "later-version-with-v1-shape-is-still-newer", "format-is-checked-before-version",
        "missing-version-is-invalid", "version-as-text-is-invalid", "version-zero-is-invalid",
        "fractional-version-is-invalid", "top-level-array-is-invalid", "missing-dishes-is-invalid",
        "exported-at-must-be-text", "one-bad-dish-refuses-the-file", "dish-without-food-is-invalid",
        "blank-name-is-invalid", "zero-servings-is-invalid", "fractional-servings-is-invalid",
        "favourite-as-text-is-invalid", "zero-quantity-is-invalid", "negative-quantity-is-invalid",
        "item-unit-is-invalid", "unknown-measured-state-is-invalid", "capitalised-cooking-method-is-invalid",
        "empty-ingredient-id-is-invalid", "bad-favourite-refuses-the-file",
    ]

    static let duplicateIds: Set<String> = [
        "identical", "name-case-ignored", "name-accents-ignored", "name-spaces-ignored", "food-order-ignored",
        "other-name-is-new", "other-quantity-is-new", "other-cooking-is-new", "other-measured-state-is-new",
        "other-unit-is-new", "one-more-food-is-new", "repeated-food-counts", "labels-compare-folded",
        "id-never-equals-label", "label-ignored-when-ids-match",
    ]

    // MARK: - Shapes

    private static func food(_ json: TestJSON) -> DishFileFood {
        DishFileFood(
            ingredientId: json["ingredientId"]?.string, label: json["label"]?.string,
            quantity: json["quantity"]?.number ?? 0, unit: json["unit"]?.string ?? "",
            cookingMethod: json["cookingMethod"]?.string ?? "", measuredState: json["measuredState"]?.string ?? "")
    }

    private static func dish(_ json: TestJSON) -> DishFileDish {
        DishFileDish(
            name: json["name"]?.string ?? "", servings: Int(json["servings"]?.number ?? 1),
            favourite: json["favourite"]?.bool ?? false, ingredients: (json["ingredients"]?.array ?? []).map(food))
    }

    private static func foodFields(_ food: DishFileFood) -> [String: TestJSON] {
        var object: [String: TestJSON] = [
            "quantity": .number(food.quantity), "unit": .string(food.unit),
            "cookingMethod": .string(food.cookingMethod), "measuredState": .string(food.measuredState),
        ]
        if let id = food.ingredientId { object["ingredientId"] = .string(id) }
        if let label = food.label { object["label"] = .string(label) }
        return object
    }

    private static func json(_ dish: ImportedDish) -> TestJSON {
        .object([
            "name": .string(dish.name), "servings": .number(Double(dish.servings)), "favourite": .bool(dish.favourite),
            "alreadyHere": .bool(dish.alreadyHere),
            "ingredients": .array(dish.ingredients.map { food in
                var object = foodFields(food.food)
                object["resolution"] = .string(food.resolution.rawValue)
                return .object(object)
            }),
        ])
    }

    private static func json(_ favourite: ImportedFavourite) -> TestJSON {
        var object = foodFields(favourite.food.food)
        object["resolution"] = .string(favourite.food.resolution.rawValue)
        object["key"] = favourite.key.map(TestJSON.string) ?? .null
        object["alreadyHere"] = .bool(favourite.alreadyHere)
        return .object(object)
    }

    /// The vectors' store as the phone keeps it: dishes with their star as a "dish:<id>" pin, and starred foods.
    private static func store(_ json: TestJSON) throws -> ([Dish], FavouritesState) {
        let now = Date(timeIntervalSince1970: 1_796_000_000)
        var pinned: [String] = []
        let dishes = (json["dishes"]?.array ?? []).map { raw -> Dish in
            let items = (raw["ingredients"]?.array ?? []).map { food in
                DishItem(
                    ingredientId: food["ingredientId"]?.string, label: food["label"]?.string ?? "",
                    quantity: food["quantity"]?.number ?? 0, unit: food["unit"]?.string ?? "g",
                    cookingMethod: food["cookingMethod"]?.string ?? "", measuredState: food["measuredState"]?.string ?? "")
            }
            let dish = Dish(
                name: raw["name"]?.string ?? "", servings: Int(raw["servings"]?.number ?? 1), items: items,
                createdAt: now, updatedAt: now, useCount: 3, kcalPerPortion: 412)
            if raw["favourite"]?.bool == true { pinned.append(dishFavouriteKey(dish.id)) }
            return dish
        }
        let favourites = try (json["favourites"]?.array ?? []).map { food in
            FavouriteFood(
                ingredientId: try #require(food["ingredientId"]?.string), label: food["label"]?.string ?? "",
                quantity: food["quantity"]?.number ?? 0, unit: food["unit"]?.string ?? "g",
                cookingMethod: food["cookingMethod"]?.string ?? "", measuredState: food["measuredState"]?.string ?? "")
        }
        return (dishes, FavouritesState(pinned: pinned + favourites.map(\.key), favourites: favourites))
    }

    private static func storeFood(
        _ id: String?, _ label: String, _ quantity: Double, _ unit: String, _ method: String, _ state: String
    ) -> TestJSON {
        .object([
            "ingredientId": id.map(TestJSON.string) ?? .null, "label": .string(label), "quantity": .number(quantity),
            "unit": .string(unit), "cookingMethod": .string(method), "measuredState": .string(state),
        ])
    }

    private static func storeJSON(_ dishes: [Dish], _ favourites: FavouritesState) -> TestJSON {
        .object([
            "dishes": .array(dishes.map { dish in
                .object([
                    "name": .string(dish.name), "servings": .number(Double(dish.servings)),
                    "favourite": .bool(favourites.isStarred(dishFavouriteKey(dish.id))),
                    "ingredients": .array(dish.items.map {
                        storeFood($0.ingredientId, $0.label, $0.quantity, $0.unit, $0.cookingMethod, $0.measuredState)
                    }),
                ])
            }),
            "favourites": .array(favourites.starredFoods.map {
                storeFood($0.ingredientId, $0.label, $0.quantity, $0.unit, $0.cookingMethod, $0.measuredState)
            }),
        ])
    }

    private static func date(_ text: String) throws -> Date {
        try #require(ISO8601DateFormatter().date(from: text))
    }
}

/// JSON that keeps `true` apart from `1` and re-encodes a vector's `file` as written. `VectorCorpus` reads
/// through JSONSerialization, where swift-corelibs-foundation does not promise that distinction.
enum TestJSON: Codable, Equatable {
    case null
    case bool(Bool)
    case number(Double)
    case string(String)
    case array([TestJSON])
    case object([String: TestJSON])

    init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self = .null
        } else if let value = try? container.decode(Bool.self) {
            self = .bool(value)
        } else if let value = try? container.decode(Double.self) {
            self = .number(value)
        } else if let value = try? container.decode(String.self) {
            self = .string(value)
        } else if let value = try? container.decode([TestJSON].self) {
            self = .array(value)
        } else {
            self = .object(try container.decode([String: TestJSON].self))
        }
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .null: try container.encodeNil()
        case .bool(let value): try container.encode(value)
        case .number(let value): try container.encode(value)
        case .string(let value): try container.encode(value)
        case .array(let value): try container.encode(value)
        case .object(let value): try container.encode(value)
        }
    }

    subscript(key: String) -> TestJSON? {
        if case .object(let object) = self { return object[key] }
        return nil
    }

    var string: String? { if case .string(let value) = self { value } else { nil } }
    var number: Double? { if case .number(let value) = self { value } else { nil } }
    var bool: Bool? { if case .bool(let value) = self { value } else { nil } }
    var array: [TestJSON]? { if case .array(let value) = self { value } else { nil } }
    var object: [String: TestJSON]? { if case .object(let value) = self { value } else { nil } }
}

/// The dish-file suites, read with `TestJSON`.
enum DishFileCorpus {
    struct Case {
        let id: String
        let why: String
        let input: [String: TestJSON]
        let expected: TestJSON
    }

    static func cases(_ suite: String) throws -> [Case] {
        let url = VectorCorpus.vectorsDirectory.appendingPathComponent("\(suite).json")
        let root = try JSONDecoder().decode(TestJSON.self, from: Data(contentsOf: url))
        let cases = try (root["cases"]?.array ?? []).map { raw in
            Case(
                id: try #require(raw["id"]?.string), why: raw["why"]?.string ?? "",
                input: try #require(raw["input"]?.object), expected: try #require(raw["expected"]))
        }
        #expect(cases.count == (try VectorCorpus.index().suites[suite]), "\(suite) case count disagrees with index.json")
        return cases
    }
}
