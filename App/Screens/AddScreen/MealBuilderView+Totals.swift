// SPDX-License-Identifier: MPL-2.0

import SwiftUI
import PocketNutritionCore

/// Dish mode's live total, and the dishes applied to it (a slot's foods carry their own figures instead).
///
/// Summed here rather than requested: `POST /nutrition` answers per item, and summing on the client keeps
/// the total honest when one row fails to resolve, so the visible rows always add up to the total shown.
extension MealBuilderView {

    // MARK: - Totals

    /// Summed here rather than requested: `POST /nutrition` answers per item, and summing on the client
    /// keeps the total honest when one row fails to resolve — the visible rows always add up to the
    /// total shown. Ported from the former `ResultsView`. A row the server could not compute
    /// (`available: false`) knows nothing, so it makes every sum a minimum.
    var totals: MacroSums { MacroSums((results ?? []).map(\.totals)) }

    /// Rows the server answered with `available: false`, by row id. Read from `profileCache`, which
    /// keeps each row's last server answer under its id, rather than by zipping `results` with `items`:
    /// that zip is empty whenever the two are out of step (a row added or removed while a request is
    /// in flight), and a meal saved in that window would lose the flag while its totals still left
    /// the row out.
    var unavailableRowIds: Set<String> {
        Set(items.filter { profileCache[$0.id]?.profile.isAvailable == false }.map(\.id))
    }

    /// Analysed, and not one row could be computed: there is no total to show, not a total of 0.
    var hasNoCountableResult: Bool {
        guard let results, !results.isEmpty else { return false }
        return results.countable.isEmpty
    }

    /// "P 37 g · G 78 g · L 14 g": whole grams, as the Journal writes a meal (`journalDay.macroSummary`).
    var macroSummary: String {
        macroSummaryText(
            protein: totals.proteinG, carbs: totals.carbohydratesG, fat: totals.fatG,
            lang: LanguageSettings.shared.effective)
    }

    /// Debounced the same way `scheduleSearch` is, and for the same reason: a burst of changes — every
    /// keystroke typing an exact weight, every 75 ms step while a stepper is held, several rows added
    /// from a multi-term confirm — should cost one request 400 ms after the last change, not one per
    /// mutation. The debounce alone is what keeps this to one request: each new mutation cancels
    /// `recomputeTask` and restarts the wait, so a continuous hold or a fast typist never lets the
    /// timer complete until they actually pause, and a hold lasting several seconds costs the same one
    /// request a hold lasting 400 ms would.
    ///
    /// Deliberately **not** gated on `expandedItemId` any more — an earlier revision only recomputed
    /// once a row closed, on the reasoning that dragging a stepper open should not call the server per
    /// frame. That reasoning was sound but the fix was wrong: the debounce above already prevents that
    /// on its own, and gating on the row being closed meant the total stayed stale for as long as
    /// someone was still looking at the row they had just finished typing an exact number into — which
    /// is exactly when they most want to see it update.
    func scheduleRecompute(debounced: Bool = true) {
        recomputeTask?.cancel()
        guard !items.isEmpty else {
            results = nil
            errorMessage = nil
            profileCache = [:]
            return
        }

        // A pure quantity change against rows every one of which already has a same-method,
        // same-state server baseline needs no request at all — see `locallyRescaledResults`. This is
        // the common case a typed weight or a stepper tap hits, and it resolves instantly rather than
        // waiting out the debounce below, because there is no network round trip to wait for.
        // Quick-add rows carry their own energy and are never sent: with nothing else in the meal there is
        // no request at all.
        if !items.contains(where: { !$0.isQuickAddRow }) {
            results = merged([], into: items)
            errorMessage = nil
            isComputingTotals = false
            return
        }

        if let rescaled = locallyRescaledResults() {
            results = rescaled
            errorMessage = nil
            isComputingTotals = false
            return
        }

        recomputeTask = Task {
            if debounced {
                try? await Task.sleep(for: .milliseconds(400))
                guard !Task.isCancelled else { return }
            }
            isComputingTotals = true
            do {
                // Snapshotted rather than read again after the `await` below: `items` could have
                // changed while the request was in flight, and the cache must remember what was
                // actually asked for, not whatever is on screen by the time the answer arrives.
                let snapshot = items
                let requested = snapshot.filter { !$0.isQuickAddRow }
                let profiles = try await PocketNutritionApi.shared.analyse(requested.map { $0.asRequest() })
                results = merged(profiles, into: snapshot)
                errorMessage = nil
                for (item, profile) in zip(requested, profiles) {
                    profileCache[item.id] = ProfileBaseline(
                        quantity: item.quantity,
                        cookingMethod: item.cookingMethod,
                        measuredState: item.measuredState,
                        profile: profile
                    )
                }
            } catch {
                guard !Task.isCancelled else { return }
                errorMessage = Strings.active.failureText(error)
            }
            isComputingTotals = false
        }
    }

    /// The server's answers for the real rows, with each quick-add row's own energy put back in place, so
    /// `results` stays aligned with `items` row for row.
    func merged(_ profiles: [NutritionalProfile], into rows: [MealIngredient]) -> [NutritionalProfile] {
        var answers = profiles.makeIterator()
        return rows.compactMap { $0.isQuickAddRow ? Self.quickAddProfile($0) : answers.next() }
    }

    /// Energy only: the person typed a calorie figure, so every other nutrient is unknown, not zero.
    static func quickAddProfile(_ row: MealIngredient) -> NutritionalProfile {
        NutritionalProfile(
            name: row.label, quantity: row.quantity, unit: "kcal", cookingMethod: "", measuredState: "",
            energyKcal: row.quantity, proteinG: nil, fatG: nil, carbohydratesG: nil, fiberG: nil, sugarsG: nil,
            nutrients: NutrientTotals(["energyKcal": row.quantity]))
    }

    /// One server-confirmed answer for one row, and the exact inputs it was correct for. A cached
    /// answer is only reusable while `cookingMethod` and `measuredState` still match — those change
    /// the yield-adjusted per-gram values in a way quantity alone does not, so a method or state change
    /// always falls through to a real request, same as a brand-new row with no entry at all.
    struct ProfileBaseline {
        let quantity: Double
        let cookingMethod: String
        let measuredState: String
        let profile: NutritionalProfile
    }

    /// `nil` unless every current row has a cached baseline at its current cooking method and measured
    /// state — in which case this scales each baseline profile by `quantity / baseline.quantity` and
    /// returns the result, needing no request. A single row failing that test (new, or its method/state
    /// moved on from its baseline) means the whole meal falls back to one real request instead — the
    /// endpoint answers for the whole list at once, so there is no partial-request shape to reuse here.
    func locallyRescaledResults() -> [NutritionalProfile]? {
        var rescaled: [NutritionalProfile] = []
        rescaled.reserveCapacity(items.count)
        for item in items {
            if item.isQuickAddRow {
                rescaled.append(Self.quickAddProfile(item))
                continue
            }
            guard let baseline = profileCache[item.id],
                  baseline.cookingMethod == item.cookingMethod,
                  baseline.measuredState == item.measuredState,
                  baseline.quantity > 0
            else { return nil }
            rescaled.append(baseline.profile.scaled(to: item.quantity, from: baseline.quantity))
        }
        return rescaled
    }

    /// A row's energy from the meal's last answer, for the tray's rows. Nil while the answer does not line
    /// up with the rows (a request in flight), and for a row the server could not compute.
    func rowKcal(_ id: String) -> Double? {
        answer(for: id)?.totals.energyKcal
    }

    /// The rows the server answered without their energy, protein, fat or carbohydrate ("Données incomplètes").
    func isRowIncomplete(_ id: String) -> Bool {
        guard let row = items.first(where: { $0.id == id }), !row.isQuickAddRow else { return false }
        return answer(for: id)?.isIncomplete ?? false
    }

    private func answer(for id: String) -> NutritionalProfile? {
        guard let results, results.count == items.count, let index = items.firstIndex(where: { $0.id == id })
        else { return nil }
        return results[index]
    }

    // MARK: - Dishes

    /// A dish applied to this meal. Its rows are ordinary rows; `base` keeps each row's quantity as saved
    /// in the dish (for `servings` portions), so a portion step rescales from the dish, not from a row the
    /// person may have edited since.
    struct DishGroup: Identifiable, Equatable {
        let id = UUID()
        let dishId: UUID
        let name: String
        let servings: Int
        var parts: Double
        var base: [String: Double]
    }

    enum ListEntry: Identifiable {
        case group(DishGroup)
        case row(String)

        var id: String {
            switch self {
            case .group(let group): "group-\(group.id.uuidString)"
            case .row(let id): id
            }
        }
    }

    /// The meal list: each dish's head just before its first row; a folded dish hides its rows.
    var listEntries: [ListEntry] {
        var entries: [ListEntry] = []
        var emitted: Set<UUID> = []
        for item in items {
            if let group = dishGroups.first(where: { $0.base[item.id] != nil }) {
                if emitted.insert(group.id).inserted { entries.append(.group(group)) }
                if !expandedGroups.contains(group.id) { continue }
            }
            entries.append(.row(item.id))
        }
        return entries
    }

    func groupMembers(_ group: DishGroup) -> [MealIngredient] {
        items.filter { group.base[$0.id] != nil }
    }

    func groupKcal(_ group: DishGroup) -> NutrientSum? {
        guard let results, results.count == items.count else { return nil }
        return nutrientSum(zip(items, results).filter { group.base[$0.0.id] != nil }.map(\.1.totals.energyKcal))
    }

    func deleteEntry(_ entry: ListEntry) {
        switch entry {
        case .row(let id): remove(id)
        case .group(let group): group.base.keys.forEach(remove)
        }
    }

    func setParts(_ parts: Double, for groupId: UUID) {
        guard let index = dishGroups.firstIndex(where: { $0.id == groupId }) else { return }
        dishGroups[index].parts = parts
        let group = dishGroups[index]
        for (rowId, saved) in group.base {
            guard let row = items.firstIndex(where: { $0.id == rowId }) else { continue }
            items[row] = items[row].resized(to: scaleDishQuantity(saved, servings: Double(group.servings), parts: parts))
        }
    }
}

extension NutritionalProfile {
    /// Rescales every quantity-dependent field to `newQuantity`, given it was correct at `oldQuantity`.
    /// Name, unit, cooking method and measured state are unaffected by how much of the food there is,
    /// so only the nutrient fields move. Optional fields stay optional under scaling — multiplying
    /// `nil` by a ratio would manufacture a fibre or sugar figure the server never actually sent.
    func scaled(to newQuantity: Double, from oldQuantity: Double) -> NutritionalProfile {
        let ratio = newQuantity / oldQuantity
        return NutritionalProfile(
            name: name,
            quantity: newQuantity,
            unit: unit,
            cookingMethod: cookingMethod,
            measuredState: measuredState,
            energyKcal: energyKcal.map { $0 * ratio },
            proteinG: proteinG.map { $0 * ratio },
            fatG: fatG.map { $0 * ratio },
            carbohydratesG: carbohydratesG.map { $0 * ratio },
            fiberG: fiberG.map { $0 * ratio },
            sugarsG: sugarsG.map { $0 * ratio },
            nutrients: nutrients.scaled(by: ratio),
            isAvailable: isAvailable
        )
    }
}
