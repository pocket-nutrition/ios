// SPDX-License-Identifier: MPL-2.0

import Foundation
import Network
import Observation
import PocketNutritionCore

/// Everything the person does to the foods of a slot (website#201): add them from the add screen, edit one in
/// its sheet, delete it, put it back, copy one of yesterday's slots into today's. Each action is saved at once,
/// through Core's `SlotFoods` functions (`addingFoods`, `editingFood`, `removingFood`, `undoing`,
/// `copyingMeals`), which the unit tests pin.
///
/// A food is its own record (part C). A record whose figures changed is written `pending` and asked from
/// `POST /nutrition` here: "calcul…" while the request runs, "à calculer" when it could not be made. Pending
/// records are asked again by `retry` (website#212): every 30 s while the app is in front, when it comes to the
/// front, when the network comes back and after any answer; one attempt at a time, and never two requests for one
/// record.
///
/// One for the app (`PocketNutritionApp`), so Aujourd'hui, the Journal and the add screen share its snackbar and
/// its requests, and a request started from a sheet finishes after the sheet closes.
@MainActor
@Observable
final class SlotFoodEditor {

    /// The snackbar on screen: what was just done, with "Annuler", or a change that could not be saved.
    struct UndoOffer: Identifiable {
        let id = UUID()
        let message: String
        /// The change "Annuler" takes back, and the meals as they were before it. Nil for a failure.
        let patch: JournalPatch?
        let originals: [MealRecordPayload]

        var canUndo: Bool { patch != nil }
    }

    /// Where a food's figures stand, for its row and its sheet.
    enum FoodState: Equatable {
        /// Its own figures are in the journal (or it is an older food saved without them).
        case saved
        /// The server is being asked, or the sheet's change waits out its short pause.
        case computing
        /// Saved without figures: asked again by `retry`.
        case toCompute
    }

    private(set) var offer: UndoOffer?
    /// Foods whose figures are being asked, or whose sheet change waits out its pause: "calcul…".
    private(set) var computingItems: Set<UUID> = []
    /// When the foods saved without their figures are asked again, for the retry line.
    let retry = PendingRetryScheduler()

    @ObservationIgnored private let store: JournalStore
    @ObservationIgnored private var computingRecords: Set<String> = []
    @ObservationIgnored private var editTasks: [UUID: Task<Void, Never>] = [:]
    @ObservationIgnored private var offerTask: Task<Void, Never>?
    @ObservationIgnored private var monitor: NWPathMonitor?
    /// False while the path monitor says there is no network: a failure then reads "Hors ligne", whatever its error.
    @ObservationIgnored private var isPathSatisfied = true

    /// How long "Annuler" stays offered.
    private static let undoWindow: Duration = .seconds(5)
    /// The pause before a sheet's change is saved and asked, for a stepper held down or a weight typed.
    private static let editDebounce: Duration = .milliseconds(400)

    init(store: JournalStore) {
        self.store = store
        retry.attempt = { [weak self] in await self?.askPending() }
    }

    // MARK: - State

    /// A food's state, from its record's `pending` mark and the requests running now.
    func state(of itemId: UUID) -> FoodState {
        if computingItems.contains(itemId) { return .computing }
        guard let meal = store.meals.first(where: { $0.items.contains { $0.id == itemId } }),
              let item = meal.items.first(where: { $0.id == itemId }),
              isAwaitingFigures(item.record, in: meal.record)
        else { return .saved }
        return .toCompute
    }

    /// Whether the retry line shows for these foods: one of them waits for its figures and the retries are under
    /// way.
    func showsRetryLine(for itemIds: [UUID]) -> Bool {
        retry.schedule.phase != .idle && itemIds.contains { state(of: $0) != .saved }
    }

    // MARK: - Add

    /// Foods put into `slot` on `day`: one record each, dated `slotTime` (now in the slot of the moment, else the
    /// slot's usual time on that day), or `at` when given (a capture's time). Then the snackbar, whose "Annuler"
    /// deletes them all, unless `offersUndo` is false: the add screen carries its own "Annuler" in the slot bar's
    /// strip (website#211) and takes the patch back with `undoAdd`.
    @discardableResult
    func add(
        _ items: [MealItem], to slot: MealSlot, on day: Date, at date: Date? = nil, offersUndo: Bool = true
    ) -> JournalPatch? {
        guard !items.isEmpty else { return nil }
        let now = Date()
        let savedAt = date ?? slotTime(for: slot, on: day, now: now)
        let patch = addingFoods(
            items.map(\.record), to: slot, savedAt: savedAt.timeIntervalSince1970, now: now.timeIntervalSince1970,
            newId: { UUID().uuidString.lowercased() })
        write(patch)
        if offersUndo {
            let message = items.count == 1
                ? Strings.active.slotFoodAdded(items[0].label) : Strings.active.slotFoodsAdded(items.count)
            offerUndo(message, patch: patch, originals: [])
        }
        computeSoon(patch.toCompute)
        return patch
    }

    /// Copies yesterday's meals of one slot (`sameAsYesterday`) into today's `slot`, then offers to take them back.
    func copyYesterday(_ meals: [MealRecordPayload], to slot: MealSlot) {
        let now = Date()
        let copies = copyingMeals(
            meals, to: slot, savedAt: slotTime(for: slot, on: now, now: now).timeIntervalSince1970,
            now: now.timeIntervalSince1970, newId: { UUID().uuidString.lowercased() })
        guard !copies.isEmpty else { return }
        let patch = JournalPatch(upserts: copies)
        write(patch)
        offerUndo(Strings.active.slotFoodsAdded(copies.flatMap(\.items).count), patch: patch, originals: [])
        computeSoon(patch.toCompute)
    }

    // MARK: - Edit

    /// The food's portion or cooking changed in its sheet: after a short pause it is saved without figures
    /// (an older meal's food split out into its own record) and asked from the server.
    func edit(_ itemId: UUID, to row: MealIngredient) {
        editTasks[itemId]?.cancel()
        computingItems.insert(itemId)
        editTasks[itemId] = Task { [weak self] in
            try? await Task.sleep(for: Self.editDebounce)
            guard !Task.isCancelled else { return }
            await self?.writeEdit(itemId, row: row)
        }
    }

    private func writeEdit(_ itemId: UUID, row: MealIngredient) async {
        // The request about to start says "calcul…" from here on (`compute`).
        editTasks[itemId] = nil
        computingItems.remove(itemId)
        guard let meal = holding(itemId), let current = meal.items.first(where: { $0.id == itemId.recordId })
        else { return }
        var item = row.asMealItem().record
        item.id = current.id
        guard let patch = editingFood(
            item, in: meal, now: Date().timeIntervalSince1970, newMealId: UUID().uuidString.lowercased())
        else { return }
        _ = await apply(patch)
    }

    // MARK: - Delete, undo

    /// Deletes one food, then offers to put it back.
    func delete(_ itemId: UUID) async {
        cancelEdit(itemId)
        guard let meal = holding(itemId),
              let label = meal.items.first(where: { $0.id == itemId.recordId })?.label,
              let patch = removingFood(itemId.recordId, from: meal, now: Date().timeIntervalSince1970)
        else { return }
        guard await apply(patch) else { return }
        offerUndo(Strings.active.slotFoodDeleted(label), patch: patch, originals: [meal])
    }

    /// "Annuler": what the last action changed, put back as it was.
    func undo() {
        guard let offer, let patch = offer.patch else { return }
        offerTask?.cancel()
        self.offer = nil
        restore(patch, originals: offer.originals)
    }

    /// The add screen strip's "Annuler" (website#211): the foods `patch` added are deleted, whatever their sheet or
    /// the strip changed since, since an edit keeps a food's record.
    func undoAdd(_ patch: JournalPatch) {
        let ids = patch.upserts.flatMap(\.items).compactMap { UUID(uuidString: $0.id) }
        ids.forEach(cancelEdit)
        restore(patch, originals: [])
    }

    private func restore(_ patch: JournalPatch, originals: [MealRecordPayload]) {
        // Dated now, so the restored meals win over the change, its computed figures included.
        let restore = undoing(patch, originals: originals, now: Date().timeIntervalSince1970)
        write(restore)
        computeSoon(restore.toCompute)
    }

    func dismissOffer() {
        offerTask?.cancel()
        offer = nil
    }

    // MARK: - Figures

    /// Follows the network (Network framework, no permission): each time a path is available, what was saved
    /// offline is asked at once. The first update arrives at once, which covers launch.
    func watchNetwork() {
        guard monitor == nil else { return }
        let monitor = NWPathMonitor()
        monitor.pathUpdateHandler = { [weak self] path in
            let isSatisfied = path.status == .satisfied
            Task { @MainActor in self?.pathChanged(isSatisfied: isSatisfied) }
        }
        monitor.start(queue: DispatchQueue(label: "org.pocketnutrition.slot-foods.path"))
        self.monitor = monitor
    }

    private func pathChanged(isSatisfied: Bool) {
        isPathSatisfied = isSatisfied
        if isSatisfied { retry.retryNow() }
    }

    /// One attempt of `retry`: every record still waiting for its figures, asked together.
    private func askPending() async {
        let ids = store.meals.filter(\.isPending).map(\.recordId)
        await withTaskGroup(of: Void.self) { group in
            for id in ids { group.addTask { await self.compute(id) } }
        }
    }

    /// The records an add or an edit left pending, asked right away.
    private func computeSoon(_ ids: [String]) {
        for id in ids { Task { await compute(id) } }
    }

    /// One record's figures, written only if the record has not changed meanwhile; a record changed meanwhile
    /// and still pending is asked again. A failure leaves it pending ("à calculer") and tells `retry` why, unless
    /// the request itself is wrong (`pendingOutcome`): its foods are then written unavailable.
    private func compute(_ id: String) async {
        guard !computingRecords.contains(id), let meal = record(id), meal.isPending else { return }
        computingRecords.insert(id)
        let itemIds = Set(store.meals.first { $0.recordId == id }?.items.map(\.id) ?? [])
        computingItems.formUnion(itemIds)
        let result: Result<MealRecordPayload, any Error>
        do {
            result = .success(try await answer(meal))
        } catch {
            result = .failure(error)
        }
        computingRecords.remove(id)
        computingItems.subtract(itemIds.filter { editTasks[$0] == nil })
        switch result {
        case .success(let answered):
            guard let stored = record(id), stored.updatedAt == meal.updatedAt else { return await compute(id) }
            write(JournalPatch(upserts: [answered]))
            // The server answered: anything else saved offline can be asked now.
            retry.retryNow()
        case .failure(let error):
            failed(meal, error)
        }
    }

    /// Why `meal`'s request failed, for `retry`; on iOS a path without network always reads "Hors ligne".
    private func failed(_ meal: MealRecordPayload, _ error: any Error) {
        guard !(error is CancellationError) else { return }
        let failure = isPathSatisfied ? (error as? ApiError ?? .malformedResponse) : .offline
        switch pendingOutcome(of: failure) {
        case .retry(let reason):
            retry.failed(reason)
        case .unavailable:
            let answers = requestedFoods(meal).map { _ in
                FoodAnswer(isAvailable: false, macros: .zero, nutrients: .empty)
            }
            guard let stored = record(meal.id), stored.updatedAt == meal.updatedAt,
                  let written = answering(meal, with: answers, updatedAt: Date().timeIntervalSince1970)
            else { return }
            write(JournalPatch(upserts: [written]))
        }
    }

    // MARK: - Writing

    /// Writes `patch`, then asks the server for the records it left pending. A patch whose totals depend on
    /// the server (a meal saved before per-food figures) is written only with its answer; false when that
    /// answer could not be had.
    private func apply(_ patch: JournalPatch) async -> Bool {
        var patch = patch
        if !patch.isExact {
            do {
                var answered: [MealRecordPayload] = []
                for meal in patch.upserts {
                    answered.append(meal.isPending ? try await answer(meal) : meal)
                }
                patch.upserts = answered
            } catch {
                show(UndoOffer(message: Strings.active.failureText(error), patch: nil, originals: []))
                return false
            }
        }
        write(patch)
        computeSoon(patch.toCompute)
        return true
    }

    /// The server's answer for a record's foods, written into it (`pending` cleared).
    private func answer(_ meal: MealRecordPayload) async throws -> MealRecordPayload {
        let foods = requestedFoods(meal)
        let profiles: [NutritionalProfile] = foods.isEmpty
            ? []
            : try await PocketNutritionApi.shared.analyse(foods.map(Self.request))
        let answers = profiles.map {
            FoodAnswer(
                isAvailable: $0.isAvailable,
                macros: .init(
                    energyKcal: $0.energyKcal, proteinG: $0.proteinG, carbohydratesG: $0.carbohydratesG, fatG: $0.fatG),
                nutrients: $0.nutrients)
        }
        guard let answered = answering(meal, with: answers, updatedAt: Date().timeIntervalSince1970) else {
            throw ApiError.malformedResponse
        }
        return answered
    }

    private static func request(_ item: MealRecordPayload.Item) -> FoodItemRequest {
        FoodItemRequest(
            name: item.label, quantity: item.quantityG, unit: item.portion?.unit ?? "g",
            cookingMethod: item.cookingMethod, measuredState: item.measuredState, ingredientId: item.ingredientId)
    }

    private func write(_ patch: JournalPatch) {
        store.commit(
            upserts: patch.upserts.compactMap(SavedMeal.init(record:)),
            deletes: Set(patch.deletes.compactMap(UUID.init(uuidString:))))
        if !store.meals.contains(where: \.isPending) { retry.cleared() }
    }

    private func record(_ id: String) -> MealRecordPayload? {
        store.meals.first { $0.recordId == id }?.record
    }

    private func holding(_ itemId: UUID) -> MealRecordPayload? {
        mealHolding(itemId.recordId, in: store.meals.map(\.record))
    }

    private func cancelEdit(_ itemId: UUID) {
        editTasks[itemId]?.cancel()
        editTasks[itemId] = nil
        computingItems.remove(itemId)
    }

    private func offerUndo(_ message: String, patch: JournalPatch, originals: [MealRecordPayload]) {
        show(UndoOffer(message: message, patch: patch, originals: originals))
    }

    private func show(_ offer: UndoOffer) {
        offerTask?.cancel()
        self.offer = offer
        offerTask = Task { [weak self] in
            try? await Task.sleep(for: Self.undoWindow)
            guard !Task.isCancelled, self?.offer?.id == offer.id else { return }
            self?.offer = nil
        }
    }
}

private extension UUID {
    /// The id as records write it: lowercased.
    var recordId: String { uuidString.lowercased() }
}
