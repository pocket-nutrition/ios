// SPDX-License-Identifier: MPL-2.0

import Foundation
import PocketNutritionCore

// The two endpoints the app needs, and the shapes they exchange. Both are transcribed from the
// vendored `contract/data/openapi.patched.json` rather than from a live response, so a field the
// server stops sending fails to decode here instead of quietly becoming nil somewhere in a view.
//
// WHY HAND-WRITTEN RATHER THAN GENERATED
// The spec describes some thirty nutrients and five endpoints; this app uses four macros and two
// endpoints. A generator would produce the whole surface and the unused nine tenths would rot
// unnoticed. When the app grows into the rest of the spec, revisit — the emitter that already
// produces Tokens.swift in pocket-nutrition-contracts is the natural home for it.

// `IngredientSuggestion`, `RecipeComponent` and `AddItem` now live in PocketNutritionCore, because
// `build-meal-ingredient`, `apply-method-change` and `unpack-recipe` all take those shapes as input.
// The move cost nothing: `Decodable` is Swift standard library, so Core still imports nothing. The
// Foundation half — `JSONDecoder`, below — is what stays here.

/// One item of a `POST /nutrition` request body.
struct FoodItemRequest: Encodable, Sendable {
    let name: String?
    let quantity: Double
    let unit: String
    let cookingMethod: String
    let measuredState: String
    let ingredientId: String?
}

/// One item of a `POST /nutrition` response.
///
/// Only the fields the results screen renders are declared. Adding another nutrient is a one-line
/// change; carrying all thirty unused would obscure which ones the product actually shows.
struct NutritionalProfile: Decodable, Sendable, NutritionAnalysedItem {
    let name: String
    let quantity: Double
    let unit: String
    let cookingMethod: String
    let measuredState: String
    /// Nil is unknown, never 0, as for every other nutrient (contract 3.0.0).
    let energyKcal: Double?
    let proteinG: Double?
    let fatG: Double?
    let carbohydratesG: Double?
    let fiberG: Double?
    let sugarsG: Double?
    /// Every nutrient of the response, including the ones not shown yet, so a saved meal keeps them.
    let nutrients: NutrientTotals
    /// False when the server could not compute the item. Its figures are then unknown, whatever the
    /// macros say (zeros before contract 3.0.0) — see `NutritionAvailability`. A response without the field counts as true.
    let isAvailable: Bool

    init(
        name: String, quantity: Double, unit: String, cookingMethod: String, measuredState: String,
        energyKcal: Double?, proteinG: Double?, fatG: Double?, carbohydratesG: Double?, fiberG: Double?,
        sugarsG: Double?, nutrients: NutrientTotals, isAvailable: Bool = true
    ) {
        self.name = name
        self.quantity = quantity
        self.unit = unit
        self.cookingMethod = cookingMethod
        self.measuredState = measuredState
        self.energyKcal = energyKcal
        self.proteinG = proteinG
        self.fatG = fatG
        self.carbohydratesG = carbohydratesG
        self.fiberG = fiberG
        self.sugarsG = sugarsG
        self.nutrients = nutrients
        self.isAvailable = isAvailable
    }

    private enum CodingKeys: String, CodingKey {
        case name, quantity, unit, cookingMethod, measuredState, energyKcal, proteinG, fatG, carbohydratesG
        case fiberG, sugarsG
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            name: try c.decode(String.self, forKey: .name),
            quantity: try c.decode(Double.self, forKey: .quantity),
            unit: try c.decode(String.self, forKey: .unit),
            cookingMethod: try c.decode(String.self, forKey: .cookingMethod),
            measuredState: try c.decode(String.self, forKey: .measuredState),
            energyKcal: try c.decodeIfPresent(Double.self, forKey: .energyKcal),
            proteinG: try c.decodeIfPresent(Double.self, forKey: .proteinG),
            fatG: try c.decodeIfPresent(Double.self, forKey: .fatG),
            carbohydratesG: try c.decodeIfPresent(Double.self, forKey: .carbohydratesG),
            fiberG: try c.decodeIfPresent(Double.self, forKey: .fiberG),
            sugarsG: try c.decodeIfPresent(Double.self, forKey: .sugarsG),
            nutrients: try NutrientTotals(profileFrom: decoder),
            isAvailable: try NutritionAvailability(from: decoder).available)
    }

    /// The energy and macros a sum may count: none for an item the server could not compute.
    var totals: MealRecordPayload.Totals {
        guard isAvailable else { return .unknown }
        return .init(energyKcal: energyKcal, proteinG: proteinG, carbohydratesG: carbohydratesG, fatG: fatG)
    }

    /// Computed, but its energy, protein, fat or carbohydrate is unknown: the note "Données incomplètes".
    var isIncomplete: Bool { isAvailable && totals.isIncomplete }
}

/// `GET /reference-intakes` response. The rows decode into Core's `ReferenceRow`, which keeps only the fields
/// the calculation reads; the others (`raw`, `note`, `ageLabel`…) decode away.
struct ReferenceIntakesResponse: Codable, Sendable {
    let source: String
    let sourceUrl: String
    let values: [ReferenceRow]
}

/// One field of an ingredient a user believes is wrong, plus the corrected value if they typed one.
///
/// `category`/`code` are transcribed verbatim from `FeedbackCatalog` — see that type's own note on why
/// they must match the server's allowlist exactly.
struct FeedbackCorrection: Encodable, Sendable {
    let category: String
    let code: String
    let value: String?
    let unit: String?
}

/// `POST /feedback` request body. `ingredientId` is the food on screen, and the server stores the report
/// on it: the name alone can mean another food ("raisin" is grapes in French, raisins in English).
/// It is nil only when there is no such food, as for a barcode the catalogue does not
/// hold. `name` is what the user saw. `cookingMethod`/`measuredState`/`source` come from whatever context the report was
/// opened from and are omitted, not sent as an empty string, when that context does not have them —
/// same rule the sandbox's `FeedbackDialog` follows, because a server-minted enum value the client
/// invented is worse than an absent optional field.
struct FeedbackRequest: Encodable, Sendable {
    let name: String
    let ingredientId: String?
    let corrections: [FeedbackCorrection]
    let comment: String?
    let cookingMethod: String?
    let measuredState: String?
    let source: String?
    /// Which client the report came from, for triage. Fixed here rather than passed by each caller, so
    /// no call site can forget it: a report without it is stored under the server's fallback, which is
    /// not this app. One of the API's allowed surfaces (`FeedbackController.ALLOWED_SOURCE_SURFACES`).
    let sourceSurface = "ios"
}

/// Reference macro-nutrient values per 100 g, from `GET /ingredients/{id}`'s `referenceNutrition`.
struct ReferenceNutrition: Decodable, Sendable {
    let energyKcal: Double?
    let proteinG: Double?
    let fatG: Double?
    let carbohydratesG: Double?
    let fiberG: Double?
}

/// `GET /ingredients/{id}` response — one food by its id: what the feedback form's current-value hints read
/// (see `FeedbackCurrentValueHint`), and what turns a dictated food's id into a meal row. Declares only what the
/// app reads; the other fields the server sends decode away harmlessly, as for every type in this file.
///
/// `names` replaced the old fixed `nameFr`/`nameEn` fields in contract 2.0.0 — a generic
/// `[LocalizedText]` rather than a field pair, so a third language never needs another field added
/// here. Resolve a specific language with `pickLocalized(names, preferring:)`.
struct IngredientDetail: Decodable, Sendable {
    let names: [LocalizedText]
    let foodGroup: String?
    let referenceNutrition: ReferenceNutrition?

    // Declared for the dictated foods (`asSuggestion`). All optional: a response that omits them still decodes.
    let referenceWeightG: Double?
    let displayUnit: String?
    let servingUnits: [ServingUnit]?
    let canEatRaw: Bool?
    let canEatCooked: Bool?
    let typicalState: String?
    // Since contract 4.1.0: what a search result carries, with the same defaults.
    let servingG: Double?
    let portionMeasuredState: String?
    let yieldFactors: [String: Double]?
    let servingMode: String?
    let brand: String?
    let productType: String?
    let imageUrl: String?
    let recipeComponents: [RecipeComponent]?
}

/// Client for the public Pocket Nutrition API.
///
/// An actor because several views call it concurrently; that costs nothing here and removes the
/// question of who owns the session.
actor PocketNutritionApi {

    static let shared = PocketNutritionApi()

    /// The official Pocket Nutrition API, used unless a contributor points the app at their own
    /// server via `ApiSettings` (see `AboutView`'s "Serveur" section). No build-time switch: the
    /// override is entirely a runtime setting in the shipped app, which is what makes building a
    /// separate staging-pointed archive unnecessary.
    static let defaultBaseURL = URL(string: "https://api.pocketnutrition.org")!

    /// What every request actually goes to. Computed rather than stored — a change made from
    /// `AboutView` must take effect on the very next request, not after the app relaunches.
    private var baseURL: URL { ApiSettings.baseURL }

    private let session: URLSession
    private let decoder = JSONDecoder()
    private let encoder = JSONEncoder()

    init(session: URLSession? = nil) {
        if let session {
            self.session = session
            return
        }
        let configuration = URLSessionConfiguration.default
        // A phone on a weak connection should surface a retryable error rather than hang behind the
        // 60-second default.
        configuration.timeoutIntervalForRequest = 15
        configuration.waitsForConnectivity = false
        self.session = URLSession(configuration: configuration)
    }

    /// A search response, body and segment count together.
    ///
    /// The count cannot be derived from the rows, so it has to travel with them rather than being
    /// recomputed at the call site — see `segmentCount` below.
    struct SearchResponse {
        let rows: [IngredientSuggestion]

        /// How many ingredient phrases the server split the query into, from `X-Segment-Count`.
        ///
        /// **Not derivable on the client.** The server segments with greedy longest-match probes against
        /// the search index, so `pomme de terre` is one term and `riz poulet pomme` is three. Counting
        /// spaces here would offer a multi-select for a single potato.
        let segmentCount: Int
    }

    /// `GET /ingredients/search`. A blank query returns an empty result without calling the server: the
    /// field fires as the user types, and `q` is required by the spec.
    ///
    /// `lang` is a plain `String` parameter rather than a read of `LanguageSettings.shared` from
    /// inside this actor on purpose — that would cross an isolation boundary to reach a non-`Sendable`
    /// class. The caller (a View, on the main actor) reads the active language itself and passes it
    /// in, the same way every core function in `PocketNutritionCore` takes `lang` explicitly.
    func search(_ query: String, lang: String, limit: Int = 12) async throws -> SearchResponse {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return SearchResponse(rows: [], segmentCount: 1) }

        var components = URLComponents(
            url: baseURL.appendingPathComponent("ingredients/search"),
            resolvingAgainstBaseURL: false
        )!
        components.queryItems = [
            URLQueryItem(name: "q", value: trimmed),
            URLQueryItem(name: "lang", value: lang),
            URLQueryItem(name: "limit", value: String(limit)),
        ]
        let (rows, headers): ([IngredientSuggestion], HTTPURLResponse) =
            try await sendWithResponse(URLRequest(url: components.url!))
        return SearchResponse(rows: rows, segmentCount: Self.segmentCount(from: headers))
    }

    /// Reads `X-Segment-Count`, defaulting to 1.
    ///
    /// **The default is load-bearing, not defensive.** A server that does not send the header — an older
    /// deployment, a proxy that strips it — must degrade to today's single-add behaviour rather than to a
    /// multi-select that cannot be confirmed. Same tolerant-reader principle the contract already states
    /// for enum values, applied to a header. `Int(...)` on a malformed value gives nil and lands here too.
    private static func segmentCount(from response: HTTPURLResponse) -> Int {
        guard
            let raw = response.value(forHTTPHeaderField: "X-Segment-Count"),
            let parsed = Int(raw),
            parsed > 0
        else { return 1 }
        return parsed
    }

    /// `POST /nutrition`. The whole meal goes in one body, which is what the endpoint takes and what
    /// keeps a multi-item meal to a single round trip.
    func analyse(_ items: [FoodItemRequest]) async throws -> [NutritionalProfile] {
        var request = URLRequest(url: baseURL.appendingPathComponent("nutrition"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try encoder.encode(items)
        return try await send(request)
    }

    /// `POST /feedback`. The 201 body is an untyped acknowledgement (`additionalProperties: string`)
    /// with nothing the app renders, so it is discarded rather than decoded — decoding a value only to
    /// never read it would just be one more way for a server-side field rename to break this silently.
    ///
    /// `token` is the vault's one-hour token, never the device key. A refusal is thrown as a `ReportRefusal`.
    func submitFeedback(_ request: FeedbackRequest, token: String, vaultURL: URL) async throws {
        var urlRequest = URLRequest(url: baseURL.appendingPathComponent("feedback"))
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        urlRequest.setValue(vaultURL.absoluteString, forHTTPHeaderField: "X-Vault-Url")
        urlRequest.httpBody = try encoder.encode(request)
        try await sendReport(urlRequest)
    }

    /// `GET /ingredients/barcode/{ean13}`. `nil` means the barcode is not in the Open Food Facts
    /// catalogue — an expected, distinct outcome the spec documents on its own 404 response, not a
    /// server failure, which is why this does not throw `ApiError.badStatus` for it. Decodes straight
    /// into `IngredientSuggestion`: the response schema (`IngredientSuggestionWithNutrition`) is that
    /// same field set plus an unused `nutrition` field, which decodes away harmlessly like every other
    /// field this type does not declare.
    func lookupBarcode(_ ean13: String, lang: String) async throws -> IngredientSuggestion? {
        var components = URLComponents(
            url: baseURL.appendingPathComponent("ingredients/barcode").appendingPathComponent(ean13),
            resolvingAgainstBaseURL: false
        )!
        components.queryItems = [URLQueryItem(name: "lang", value: lang)]
        return try await sendAllowingNotFound(URLRequest(url: components.url!))
    }

    /// `GET /ingredients/{id}`. `nil` means the id is not in the index — the same "expected outcome,
    /// not a server failure" reasoning as `lookupBarcode`'s 404. Callers treat a `nil`/thrown result as
    /// "no extra hints available" rather than surfacing an error, since this only enriches a form that
    /// works without it.
    ///
    /// `lang` picks the language of a recipe's component names; the food's own names come in every language.
    func ingredientDetail(_ id: String, lang: String? = nil) async throws -> IngredientDetail? {
        // `appendingPathComponent` does not encode "/", so an id from outside could climb the path.
        // Encoded as ONE segment here, with "." and ".." refused; the voice import applies the stricter
        // `isValidIngredientId` before it ever gets this far.
        let allowed = CharacterSet.urlPathAllowed.subtracting(CharacterSet(charactersIn: "/"))
        guard !id.isEmpty, id != ".", id != "..",
              let segment = id.addingPercentEncoding(withAllowedCharacters: allowed),
              var components = URLComponents(
                  string: baseURL.appendingPathComponent("ingredients").absoluteString + "/" + segment)
        else { throw ApiError.malformedResponse }
        if let lang { components.queryItems = [URLQueryItem(name: "lang", value: lang)] }
        guard let url = components.url else { throw ApiError.malformedResponse }
        return try await sendAllowingNotFound(URLRequest(url: url))
    }

    /// `GET /reference-intakes`: the full EFSA reference table, the same for everyone. Takes no parameter on
    /// purpose — the profile (age, weight, pregnancy) is never sent to this API; the rows are selected locally.
    func referenceIntakes() async throws -> ReferenceIntakesResponse {
        try await send(URLRequest(url: baseURL.appendingPathComponent("reference-intakes")))
    }

    private func send<T: Decodable>(_ request: URLRequest) async throws -> T {
        let (decoded, _): (T, HTTPURLResponse) = try await sendWithResponse(request)
        return decoded
    }

    /// The same transport as `send`, for the one endpoint whose answer matters only when it refuses: the
    /// refusal's `error` and `Retry-After` say what to tell the person.
    private func sendReport(_ request: URLRequest) async throws {
        struct Refusal: Decodable { let error: String }
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch let error as URLError {
            throw ApiError(error)
        }

        guard let http = response as? HTTPURLResponse else { throw ApiError.malformedResponse }
        guard (200..<300).contains(http.statusCode) else {
            throw classifyReportRefusal(
                status: http.statusCode,
                errorCode: try? JSONDecoder().decode(Refusal.self, from: data).error,
                retryAfter: http.value(forHTTPHeaderField: "Retry-After"))
        }
    }

    /// The same transport as `sendWithResponse`, except a 404 is a valid outcome (`nil`) rather than
    /// `ApiError.badStatus` — only `lookupBarcode` needs this distinction, since it is the only
    /// endpoint whose spec documents 404 as a meaningful, expected answer rather than a server error.
    private func sendAllowingNotFound<T: Decodable>(_ request: URLRequest) async throws -> T? {
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch let error as URLError {
            throw ApiError(error)
        }

        guard let http = response as? HTTPURLResponse else { throw ApiError.malformedResponse }
        if http.statusCode == 404 { return nil }
        guard (200..<300).contains(http.statusCode) else { throw ApiError.badStatus(http.statusCode) }

        do {
            return try decoder.decode(T.self, from: data)
        } catch {
            throw ApiError.malformedResponse
        }
    }

    /// The same transport as `send`, handing back the `HTTPURLResponse` so a caller can read a header.
    ///
    /// Split out rather than threading an out-parameter through every call site: only search needs the
    /// headers, and `send` stays the shape the other endpoints already use.
    private func sendWithResponse<T: Decodable>(
        _ request: URLRequest
    ) async throws -> (T, HTTPURLResponse) {
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch let error as URLError {
            throw ApiError(error)
        }

        guard let http = response as? HTTPURLResponse else { throw ApiError.malformedResponse }
        guard (200..<300).contains(http.statusCode) else { throw ApiError.badStatus(http.statusCode) }

        do {
            return (try decoder.decode(T.self, from: data), http)
        } catch {
            throw ApiError.malformedResponse
        }
    }
}
