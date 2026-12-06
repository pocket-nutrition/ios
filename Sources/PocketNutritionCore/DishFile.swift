// SPDX-License-Identifier: MPL-2.0

import Foundation

// The shared dish file (meal-logging topic 6, step 7): one `.pndishes` file, the same on iOS and Android,
// that carries Mes plats and the favourite foods from one phone to another through the system share and
// open flows. The format is contracts `schemas/dish-file.v1.json` and `docs/dish-file.md`; the suites
// `dish-file`, `dish-file-duplicate`, `dish-file-export` and `dish-file-round-trip` are the contract, and
// Android's `DishFile.kt` is the same rules, tested with the same suites.
//
// The file never carries nutrition: after import, the kcal per portion come from `POST /nutrition`, as for
// any dish (`Dish.kcalPerPortion` stays nil until the Mes plats tab asks).

/// `format` of every dish file.
public let dishFileFormat = "pocket-nutrition/dishes"
/// The highest `version` this reader knows. A higher one is refused, never half-read.
public let dishFileVersion = 1
/// The file's extension and media type, declared by the app (an exported UTType).
public let dishFileExtension = "pndishes"
public let dishFileMediaType = "application/vnd.pocketnutrition.dishes+json"

/// A food as the file writes it: in a dish, or as a favourite food. `ingredientId` and/or `label`.
public struct DishFileFood: Hashable, Sendable {
    public var ingredientId: String?
    public var label: String?
    /// In `unit`.
    public var quantity: Double
    /// "g" or "ml".
    public var unit: String
    public var cookingMethod: String
    public var measuredState: String

    public init(
        ingredientId: String?, label: String?, quantity: Double, unit: String, cookingMethod: String,
        measuredState: String
    ) {
        self.ingredientId = ingredientId
        self.label = label
        self.quantity = quantity
        self.unit = unit
        self.cookingMethod = cookingMethod
        self.measuredState = measuredState
    }
}

/// A dish as the file writes it. Also the shape the duplicate rule compares, for the phone's own dishes.
public struct DishFileDish: Hashable, Sendable {
    public var name: String
    public var servings: Int
    public var favourite: Bool
    public var ingredients: [DishFileFood]

    public init(name: String, servings: Int, favourite: Bool, ingredients: [DishFileFood]) {
        self.name = name
        self.servings = servings
        self.favourite = favourite
        self.ingredients = ingredients
    }
}

/// A whole file: what export writes and what a valid file reads as.
public struct DishFile: Hashable, Sendable {
    /// UTC, seconds, "Z". Informative: ignored on import.
    public var exportedAt: String?
    public var dishes: [DishFileDish]
    public var favourites: [DishFileFood]

    public init(exportedAt: String?, dishes: [DishFileDish], favourites: [DishFileFood]) {
        self.exportedAt = exportedAt
        self.dishes = dishes
        self.favourites = favourites
    }
}

/// Why a file is refused. Each has its message (`dishFile.errorInvalid`, `errorNewer`, `errorEmpty`).
public enum DishFileRefusal: String, Error, Sendable {
    case invalid
    case newerVersion = "newer-version"
    case empty
}

// MARK: - Export

extension DishFileFood {
    /// A dish's food as the file writes it: never its portion (cached API data) nor any nutrition.
    public init(_ item: DishItem) {
        self.init(
            ingredientId: item.ingredientId.flatMap { $0.isEmpty ? nil : $0 }, label: item.label,
            quantity: item.quantity, unit: item.unit, cookingMethod: item.cookingMethod,
            measuredState: item.measuredState)
    }

    /// A favourite food with the portion it was starred with.
    public init(_ food: FavouriteFood) {
        self.init(
            ingredientId: food.ingredientId.isEmpty ? nil : food.ingredientId, label: food.label,
            quantity: food.quantity, unit: dishItemUnit(stored: food.unit, portionUnit: nil),
            cookingMethod: food.cookingMethod, measuredState: food.measuredState)
    }
}

extension DishFileDish {
    /// A dish of the phone, starred or not.
    public init(_ dish: Dish, favourite: Bool) {
        self.init(
            name: dish.name, servings: dish.servings, favourite: favourite,
            ingredients: dish.items.map(DishFileFood.init))
    }
}

/// The pin key of a dish's star, the one the shortcuts file has always used.
public func dishFavouriteKey(_ id: UUID) -> String { "dish:\(id.uuidString.lowercased())" }

/// "2026-12-02T18:40:00Z": UTC, to the second.
public func dishFileTimestamp(_ date: Date) -> String {
    let formatter = ISO8601DateFormatter()
    formatter.formatOptions = [.withInternetDateTime]
    formatter.timeZone = TimeZone(identifier: "UTC")
    return formatter.string(from: date)
}

/// The file for the phone's dishes and favourite foods, in the store's order (`dish-file-export`). A dish
/// with no food is left out, since the reader would refuse it. Favourites are the starred foods with their
/// portion; a bare pin (a food that left the journal before favourites carried a portion) has no label and
/// is skipped. Ids, dates, use counts, portions and the cached kcal stay on the phone.
public func exportDishFile(dishes: [Dish], favourites: FavouritesState, exportedAt: Date) -> DishFile {
    DishFile(
        exportedAt: dishFileTimestamp(exportedAt),
        dishes: dishes
            .filter { !$0.items.isEmpty }
            .map { dish in
                var exported = DishFileDish(dish, favourite: favourites.isStarred(dishFavouriteKey(dish.id)))
                exported.name = dish.name.trimmingCharacters(in: .whitespacesAndNewlines)
                return exported
            },
        favourites: favourites.starredFoods.map(DishFileFood.init))
}

/// The file's bytes: UTF-8 JSON, keys sorted so the same store always writes the same bytes, no byte order
/// mark. `favourite` is written only when true, `ingredientId` only when present, `label` always.
public func encodeDishFile(_ file: DishFile) -> Data {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
    // Encoding plain strings, numbers, booleans and arrays cannot fail.
    return (try? encoder.encode(DishFileDocument(file))) ?? Data()
}

private struct DishFileDocument: Encodable {
    let file: DishFile

    init(_ file: DishFile) { self.file = file }

    private enum Keys: String, CodingKey {
        case format, version, exportedAt, dishes, favourites
        case name, servings, favourite, ingredients
        case ingredientId, label, quantity, unit, cookingMethod, measuredState
    }

    func encode(to encoder: any Encoder) throws {
        var root = encoder.container(keyedBy: Keys.self)
        try root.encode(dishFileFormat, forKey: .format)
        try root.encode(dishFileVersion, forKey: .version)
        try root.encodeIfPresent(file.exportedAt, forKey: .exportedAt)
        var dishes = root.nestedUnkeyedContainer(forKey: .dishes)
        for dish in file.dishes {
            var object = dishes.nestedContainer(keyedBy: Keys.self)
            try object.encode(dish.name, forKey: .name)
            try object.encode(dish.servings, forKey: .servings)
            if dish.favourite { try object.encode(true, forKey: .favourite) }
            var foods = object.nestedUnkeyedContainer(forKey: .ingredients)
            for food in dish.ingredients { try Self.encode(food, into: &foods) }
        }
        var favourites = root.nestedUnkeyedContainer(forKey: .favourites)
        for food in file.favourites { try Self.encode(food, into: &favourites) }
    }

    private static func encode(_ food: DishFileFood, into array: inout any UnkeyedEncodingContainer) throws {
        var object = array.nestedContainer(keyedBy: Keys.self)
        try object.encodeIfPresent(food.ingredientId, forKey: .ingredientId)
        try object.encodeIfPresent(food.label, forKey: .label)
        try object.encode(food.quantity, forKey: .quantity)
        try object.encode(food.unit, forKey: .unit)
        try object.encode(food.cookingMethod, forKey: .cookingMethod)
        try object.encode(food.measuredState, forKey: .measuredState)
    }
}

// MARK: - Reading

/// Untyped JSON, so the checks can run in the contract's order and tell `true` from `1` (JSONSerialization
/// returns both as NSNumber, and only Apple's Foundation can tell them apart).
private enum JSONValue: Decodable {
    case null
    case bool(Bool)
    case number(Double)
    case string(String)
    case array([JSONValue])
    case object([String: JSONValue])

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
        } else if let value = try? container.decode([JSONValue].self) {
            self = .array(value)
        } else {
            self = .object(try container.decode([String: JSONValue].self))
        }
    }

    /// An optional field: absent and `null` both mean "not given".
    static func given(_ value: JSONValue?) -> JSONValue? {
        if case .null = value { return nil }
        return value
    }

    var string: String? { if case .string(let value) = self { value } else { nil } }
    var number: Double? { if case .number(let value) = self, value.isFinite { value } else { nil } }
    var integer: Int? {
        guard let value = number, value == value.rounded(), abs(value) < 1e15 else { return nil }
        return Int(value)
    }
}

private let dishFileUnits: Set<String> = ["g", "ml"]
private let dishFileMeasuredStates: Set<String> = ["raw", "cooked"]

/// A lower-case word: the known methods and any later one (`^[a-z][a-z0-9_]*$`).
private func isCookingMethodWord(_ text: String) -> Bool {
    guard let first = text.unicodeScalars.first, ("a"..."z").contains(first) else { return false }
    return text.unicodeScalars.allSatisfy { ("a"..."z").contains($0) || ("0"..."9").contains($0) || $0 == "_" }
}

private func nonBlank(_ value: JSONValue) -> String? {
    guard let text = value.string, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
    return text
}

private func readFood(_ value: JSONValue) -> DishFileFood? {
    guard case .object(let object) = value else { return nil }
    var ingredientId: String?
    if let given = JSONValue.given(object["ingredientId"]) {
        guard let id = given.string, !id.isEmpty else { return nil }
        ingredientId = id
    }
    var label: String?
    if let given = JSONValue.given(object["label"]) {
        guard let text = nonBlank(given) else { return nil }
        label = text
    }
    guard ingredientId != nil || label != nil,
          let quantity = object["quantity"]?.number, quantity > 0,
          let unit = object["unit"]?.string, dishFileUnits.contains(unit),
          let cookingMethod = object["cookingMethod"]?.string, isCookingMethodWord(cookingMethod),
          let measuredState = object["measuredState"]?.string, dishFileMeasuredStates.contains(measuredState)
    else { return nil }
    return DishFileFood(
        ingredientId: ingredientId, label: label, quantity: quantity, unit: unit, cookingMethod: cookingMethod,
        measuredState: measuredState)
}

private func readDish(_ value: JSONValue) -> DishFileDish? {
    guard case .object(let object) = value,
          let name = object["name"].flatMap(nonBlank),
          let servings = object["servings"]?.integer, servings >= 1,
          case .array(let rawFoods)? = object["ingredients"], !rawFoods.isEmpty
    else { return nil }
    var favourite = false
    if let given = JSONValue.given(object["favourite"]) {
        guard case .bool(let flag) = given else { return nil }
        favourite = flag
    }
    let foods = rawFoods.compactMap(readFood)
    guard foods.count == rawFoods.count else { return nil }
    return DishFileDish(name: name, servings: servings, favourite: favourite, ingredients: foods)
}

/// Reads and checks a file in the contract's order, so both apps give the same reason: JSON (after a
/// leading byte order mark), `format`, `version` an integer of at least 1, a newer version (before the
/// shape, which may have changed), the v1 shape (one bad dish or food refuses the whole file), then
/// empty. Unknown fields are ignored at every level.
public func readDishFile(_ data: Data) -> Result<DishFile, DishFileRefusal> {
    var text = String(decoding: data, as: UTF8.self)
    if text.hasPrefix("\u{FEFF}") { text.removeFirst() }
    guard let document = try? JSONDecoder().decode(JSONValue.self, from: Data(text.utf8)),
          case .object(let root) = document,
          root["format"]?.string == dishFileFormat
    else { return .failure(.invalid) }
    guard let version = root["version"]?.integer, version >= 1 else { return .failure(.invalid) }
    guard version <= dishFileVersion else { return .failure(.newerVersion) }

    var exportedAt: String?
    if let given = JSONValue.given(root["exportedAt"]) {
        guard let text = given.string else { return .failure(.invalid) }
        exportedAt = text
    }
    guard case .array(let rawDishes)? = root["dishes"] else { return .failure(.invalid) }
    let dishes = rawDishes.compactMap(readDish)
    guard dishes.count == rawDishes.count else { return .failure(.invalid) }
    var favourites: [DishFileFood] = []
    if let given = JSONValue.given(root["favourites"]) {
        guard case .array(let rawFoods) = given else { return .failure(.invalid) }
        favourites = rawFoods.compactMap(readFood)
        guard favourites.count == rawFoods.count else { return .failure(.invalid) }
    }
    guard !dishes.isEmpty || !favourites.isEmpty else { return .failure(.empty) }
    return .success(DishFile(exportedAt: exportedAt, dishes: dishes, favourites: favourites))
}

// MARK: - Duplicates

/// The import sheet's "Déjà dans vos plats" (`dish-file-duplicate`): the same name once folded as
/// `dish-name-match` folds it, and the same foods as a multiset, in any order. A food is its id (else its
/// folded label), its exact quantity, unit, cooking method and measured state. Servings and the star are
/// not compared.
public func isSameDish(_ a: DishFileDish, _ b: DishFileDish) -> Bool {
    guard foldDishName(a.name) == foldDishName(b.name), a.ingredients.count == b.ingredients.count else {
        return false
    }
    return foodSignatures(a.ingredients) == foodSignatures(b.ingredients)
}

private struct FoodSignature: Hashable {
    let identity: String
    let quantity: Double
    let unit: String
    let cookingMethod: String
    let measuredState: String
}

private func foodSignatures(_ foods: [DishFileFood]) -> [FoodSignature: Int] {
    var counts: [FoodSignature: Int] = [:]
    for food in foods {
        let identity = food.ingredientId.flatMap { $0.isEmpty ? nil : "id:\($0)" }
            ?? "label:\(foldDishName(food.label ?? ""))"
        let signature = FoodSignature(
            identity: identity, quantity: food.quantity, unit: food.unit, cookingMethod: food.cookingMethod,
            measuredState: food.measuredState)
        counts[signature, default: 0] += 1
    }
    return counts
}

// MARK: - Import

/// How an imported food is looked up.
public enum FoodResolution: String, Sendable {
    /// Its id is in the catalogue: kept, with the file's label or else the catalogue's name.
    case catalogue
    /// No id: kept as written; `POST /nutrition` reads the name, as on the phone that wrote it.
    case label
    /// Its id is no longer in the catalogue: the id is dropped and the label used. Flagged "À vérifier".
    case labelFallback = "label-fallback"
    /// Unknown id and no label: kept by its id and flagged; the API reports it unavailable.
    case unresolved

    /// Shown "À vérifier" in the dish's screen: nothing is guessed silently.
    public var needsCheck: Bool { self == .labelFallback || self == .unresolved }
}

public struct ImportedFood: Hashable, Sendable {
    public var food: DishFileFood
    public var resolution: FoodResolution
}

public struct ImportedDish: Hashable, Sendable {
    public var name: String
    public var servings: Int
    public var favourite: Bool
    /// The same name and foods as a dish already on the phone: the row starts unticked.
    public var alreadyHere: Bool
    public var ingredients: [ImportedFood]
}

public struct ImportedFavourite: Hashable, Sendable {
    public var food: ImportedFood
    /// "food:<id>|<method>|<state>"; nil without an id, which the phone cannot star.
    public var key: String?
    public var alreadyHere: Bool
}

/// What the import sheet shows for a valid file.
public struct DishFileImport: Hashable, Sendable {
    public var dishes: [ImportedDish]
    public var favourites: [ImportedFavourite]
}

/// Every ingredient id the file names, once each, in order: what the app asks the catalogue about.
public func dishFileIngredientIds(_ file: DishFile) -> [String] {
    var seen = Set<String>()
    return (file.dishes.flatMap(\.ingredients) + file.favourites)
        .compactMap(\.ingredientId)
        .filter { seen.insert($0).inserted }
}

private func resolve(_ food: DishFileFood, catalogue: [String: String]) -> ImportedFood {
    var resolved = food
    guard let id = food.ingredientId else { return ImportedFood(food: food, resolution: .label) }
    if let name = catalogue[id] {
        resolved.label = food.label ?? name
        return ImportedFood(food: resolved, resolution: .catalogue)
    }
    if food.label != nil {
        resolved.ingredientId = nil
        return ImportedFood(food: resolved, resolution: .labelFallback)
    }
    return ImportedFood(food: food, resolution: .unresolved)
}

/// The import sheet's content (`dish-file`): each food resolved against `catalogue` (id → the name the
/// catalogue gives it), and the dishes and favourites already on the phone marked. Duplicates are judged
/// on the foods as the file writes them, before resolution.
public func importDishFile(
    _ file: DishFile, catalogue: [String: String], existingDishes: [DishFileDish], existingFavouriteKeys: [String]
) -> DishFileImport {
    let pinned = Set(existingFavouriteKeys)
    let dishes = file.dishes.map { dish in
        ImportedDish(
            name: dish.name.trimmingCharacters(in: .whitespacesAndNewlines), servings: dish.servings,
            favourite: dish.favourite, alreadyHere: existingDishes.contains { isSameDish(dish, $0) },
            ingredients: dish.ingredients.map { resolve($0, catalogue: catalogue) })
    }
    let favourites = file.favourites.map { food in
        let resolved = resolve(food, catalogue: catalogue)
        let key = resolved.food.ingredientId.map {
            favouriteKey(ingredientId: $0, cookingMethod: resolved.food.cookingMethod,
                         measuredState: resolved.food.measuredState)
        }
        return ImportedFavourite(food: resolved, key: key, alreadyHere: key.map(pinned.contains) ?? false)
    }
    return DishFileImport(dishes: dishes, favourites: favourites)
}

extension DishItem {
    /// An imported food: no portion (it never went through the add screen), its own unit, and flagged when
    /// its id was not found. A food with no label shows its id.
    public init(imported: ImportedFood) {
        let food = imported.food
        self.init(
            ingredientId: food.ingredientId, label: food.label ?? food.ingredientId ?? "", quantity: food.quantity,
            unit: food.unit, cookingMethod: food.cookingMethod, measuredState: food.measuredState,
            toCheck: imported.resolution.needsCheck)
    }
}

/// The store after "Importer N plats": the ticked dishes appended as new dishes (new ids and dates, never
/// used, kcal unknown until the API answers), each starred one pinned, then the file's favourite foods
/// appended as the ★ does, skipping those already starred and those without an id (no pin key).
public func applyDishImport(
    dishes selected: [ImportedDish], favourites imported: [ImportedFavourite], to dishes: [Dish],
    favourites state: FavouritesState, now: Date
) -> (dishes: [Dish], favourites: FavouritesState) {
    var newDishes = dishes
    var newState = state
    for dish in selected {
        let created = Dish.new(
            name: dish.name, servings: dish.servings, items: dish.ingredients.map(DishItem.init(imported:)), now: now)
        newDishes.append(created)
        if dish.favourite { newState.pinned.append(dishFavouriteKey(created.id)) }
    }
    for favourite in imported {
        let food = favourite.food.food
        guard let id = food.ingredientId, favourite.key != nil else { continue }
        let starred = FavouriteFood(
            ingredientId: id, label: food.label ?? id, quantity: food.quantity, unit: food.unit,
            cookingMethod: food.cookingMethod, measuredState: food.measuredState)
        guard !newState.isStarred(starred.key) else { continue }
        newState = newState.toggled(starred)
    }
    return (newDishes, newState)
}

/// The default file name, "Mes plats 2026-12-02.pndishes": the date as YYYY-MM-DD in the phone's time
/// zone, never localised, so files sort by name. `template` is `dishFile.fileName` with `{date}`.
public func dishFileName(template: String, date: Date, timeZone: TimeZone = .current) -> String {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = timeZone
    let parts = calendar.dateComponents([.year, .month, .day], from: date)
    let day = String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    return template.replacingOccurrences(of: "{date}", with: day)
}

/// "200 mL", "125 g": a logged food's quantity in its own unit, whole, as the Récents rows show it. The
/// unit is the item's portion's, else grams (a meal item keeps its unit only in its portion).
public func recentQuantityText(_ quantity: Double, portionUnit: String?) -> String {
    "\(roundHalfUp(quantity)) \(dishItemUnit(stored: nil, portionUnit: portionUnit) == "ml" ? "mL" : "g")"
}
