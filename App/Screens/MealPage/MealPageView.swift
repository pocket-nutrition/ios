// SPDX-License-Identifier: MPL-2.0

import SwiftUI
import PocketNutritionCore

/// Which meal page to show: a slot of a day, opened on a food or with the add screen over it.
struct MealPageTarget: Hashable {
    let slot: MealSlot
    /// Nil: today, following the calendar.
    let day: Date?
    /// A food tapped on Aujourd'hui or in the Journal: the page opens with it selected.
    var selectedFoodId: UUID? = nil
    /// A slot's "+" or the bar's "+": the add screen opens over the page at once.
    var opensAdd = false
}

/// A meal's page (proposal E, design products/proposals/sheet-stack.md): the same page for today and for a past
/// day. Top to bottom: the slot's name (the bar's large title) and the date, the summary, the foods; at the bottom,
/// "Ajouter un aliment" at rest, the selected food's editor otherwise. Never more than one sheet over it: the add
/// screen, Cuisson or Signaler.
struct MealPageView: View {
    @Environment(\.pnTheme) private var theme
    @Environment(\.pnHeader) private var header
    let target: MealPageTarget
    /// The menu's "Enregistrer comme plat", with every food of the slot.
    let saveDish: ([MealItem]) -> Void

    @Environment(JournalStore.self) private var store
    @Environment(RecognitionEntryStore.self) private var recognitionStore
    @Environment(SlotFoodEditor.self) private var editor
    @Environment(TargetsStore.self) private var targets
    @Environment(ReferenceIntakesStore.self) private var reference
    @Environment(NutrientsShownStore.self) private var nutrientsShown
    @Environment(CurrentDay.self) private var currentDay
    @Environment(\.dismiss) private var dismiss
    @AppStorage(TargetsFeature.defaultsKey) private var isTargetsEnabled = TargetsFeature.defaultEnabled

    @State private var selectedId: UUID?
    /// The selected food as its editor changes it, ahead of the journal: the summary follows it live.
    @State private var row: MealIngredient?
    /// The selected food's last known figures, what its live figures are scaled from.
    @State private var lastFigures: FoodFigures?
    @State private var isAdding = false
    @State private var hasOpened = false
    /// The slot's foods when the add screen opened: those not among them light up when it closes.
    @State private var foodIdsBeforeAdd: Set<String> = []
    @State private var litIds: Set<UUID> = []
    @State private var isConfirmingDelete = false
    /// The bottom bar's height, kept clear under the list.
    @State private var bottomHeight: CGFloat = 0

    private var lang: String { LanguageSettings.shared.effective }
    private static let sidePadding: CGFloat = 16
    private static let spacing: CGFloat = 14
    private var slot: MealSlot { target.slot }
    private var date: Date { target.day ?? currentDay.now }

    var body: some View {
        let day = DayMeals(day: date, journal: store, recognition: recognitionStore)
        let foods = day.foods(in: slot)
        let selected = selectedId.flatMap { id in foods.first { $0.id == id } }
        ScrollView {
            VStack(alignment: .leading, spacing: Self.spacing) {
                Text(longDayDate(date, lang: lang))
                    .font(.subheadline)
                    .foregroundStyle(header.foregroundSoft)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .pnHeaderBlock(bleed: Self.sidePadding, below: Self.spacing, overlapsCard: true)
                MealSummaryCard(model: summary(day: day, selected: selected))
                if foods.isEmpty {
                    SlotEmptyCard(slot: slot, offers: yesterdayOffers(day))
                } else {
                    SlotFoodList(
                        foods: foods, editSlotFood: { select($0) },
                        deleteFood: { food in Task { await editor.delete(food.id) } },
                        selectedId: selectedId, litIds: litIds)
                }
            }
            .padding(.horizontal, Self.sidePadding)
            .padding(.bottom, 24)
            .pnHeaderBand(overlapsCard: false)
        }
        .scrollDismissesKeyboard(.interactively)
        .pnScreen()
        .pnBackControl()
        .navigationTitle(Strings.active.mealSlotName(slot))
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            if !foods.isEmpty {
                PnBarControls { ToolbarItem(placement: .primaryAction) { menu(foods).tint(header.tint) } }
            }
        }
        .safeAreaPadding(.bottom, bottomHeight)
        // An overlay rather than a safe-area inset: the editor presents the Cuisson sheet, and an inset's content
        // is rebuilt as it changes size, which left that sheet unable to close.
        .overlay(alignment: .bottom) {
            Group {
                if let selected {
                    FoodEditorPanel(
                        item: selected, row: $row,
                        kcal: foodNutrients(selected, day: day)?.nutrients["energyKcal"].map { roundHalfUp($0) },
                        onClose: { select(nil) })
                        .id(selected.id)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                } else {
                    addButton.transition(.opacity)
                }
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { bottomHeight = $0 }
        }
        .animation(.easeOut(duration: 0.2), value: selectedId)
        .overlay(alignment: .bottom) {
            if let offer = editor.offer, !isAdding {
                UndoSnackbar(offer: offer) { editor.undo() }
                    .id(offer.id)
                    .padding(.bottom, bottomHeight)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeOut(duration: 0.2), value: editor.offer?.id)
        .sheet(isPresented: $isAdding, onDismiss: { lightUpAdded(in: foods) }) {
            MealBuilderView(slot: slot, day: date)
                .presentationDetents([.large])
                .pnSheet()
        }
        .alert(Strings.active.mealSlotDeleteConfirm(slot), isPresented: $isConfirmingDelete) {
            Button(Strings.active.slotMenuDeleteAction, role: .destructive) {
                day.meals(in: slot).forEach(store.delete)
                dismiss()
            }
            Button(Strings.active.slotMenuCancel, role: .cancel) {}
        } message: {
            Text(Strings.active.slotMenuDeleteBody)
        }
        // The food's figures as the server last gave them, for its live figures while its weight changes.
        .onChange(of: selected.flatMap { savedFigures($0, day: day) }, initial: true) { _, figures in
            if let figures { lastFigures = figures }
        }
        // A deleted food takes its editor with it.
        .onChange(of: foods.map(\.id)) { _, ids in
            if let selectedId, !ids.contains(selectedId) { select(nil) }
        }
        .onAppear(perform: openOnce)
    }

    // MARK: - Selection

    private func select(_ item: MealItem?) {
        guard item?.id != selectedId else { return }
        selectedId = item?.id
        row = item.flatMap { $0.isQuickAdd ? nil : $0.asMealIngredient(id: $0.recordId) }
        lastFigures = nil
    }

    /// The target's food selected, or the add screen opened, once: coming back from a sheet does neither again.
    private func openOnce() {
        guard !hasOpened else { return }
        hasOpened = true
        if let id = target.selectedFoodId {
            let day = DayMeals(day: date, journal: store, recognition: recognitionStore)
            select(day.foods(in: slot).first { $0.id == id })
        } else if target.opensAdd {
            openAdd()
        }
    }

    // MARK: - Add

    private var addButton: some View {
        Button(action: openAdd) {
            Label(Strings.active.mealPageAddFood, systemImage: "plus")
        }
        .buttonStyle(PrimaryButtonStyle())
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(theme.screenGround.ignoresSafeArea(edges: .bottom))
        .accessibilityIdentifier("meal-page-add")
    }

    private func openAdd() {
        select(nil)
        let day = DayMeals(day: date, journal: store, recognition: recognitionStore)
        foodIdsBeforeAdd = Set(day.foods(in: slot).map(\.recordId))
        isAdding = true
    }

    /// The foods the add screen put into the slot light up, then fade out.
    private func lightUpAdded(in _: [MealItem]) {
        let foods = DayMeals(day: date, journal: store, recognition: recognitionStore).foods(in: slot)
        let fresh = Set(freshFoodIds(before: foodIdsBeforeAdd, after: foods.map(\.recordId)))
        litIds = Set(foods.filter { fresh.contains($0.recordId) }.map(\.id))
        guard !litIds.isEmpty else { return }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(500))
            withAnimation(.easeOut(duration: 1.5)) { litIds = [] }
        }
    }

    // MARK: - Summary

    private func summary(day: DayMeals, selected: MealItem?) -> MealSummaryModel {
        let outcome = isTargetsEnabled
            ? TargetsReader(journal: store, targets: targets, reference: reference).outcome(on: localDay(date))
            : .none
        let dayTargets = outcome != .none && outcome != .needsTable ? outcome.targets : nil
        let chosen = nutrientsShown.chosen(targets: targets, isTargetsEnabled: isTargetsEnabled)
        if let selected {
            return .food(
                name: selected.label, nutrients: foodNutrients(selected, day: day), targets: dayTargets,
                chosen: chosen, lang: lang, s: Strings.active)
        }
        return .meal(
            dayMeals: day.meals, slotMeals: day.meals(in: slot), targets: dayTargets, chosen: chosen, lang: lang,
            s: Strings.active)
    }

    /// The selected food's figures now: live while its weight changes (its last figures scaled), as saved
    /// otherwise; nil while the server answers for a new cooking.
    private func foodNutrients(_ item: MealItem, day: DayMeals) -> MealNutrients? {
        guard let row, let last = lastFigures, last.itemId == item.id else {
            return savedFigures(item, day: day)?.nutrients
        }
        return liveFoodNutrients(
            last.nutrients, savedQuantity: last.quantity, quantity: row.quantity,
            sameCookingAndState: row.cookingMethod == last.cookingMethod && row.measuredState == last.measuredState)
    }

    /// A food's figures as saved: every nutrient when its saved meal holds it alone, its P/G/L and kcal otherwise,
    /// the typed kcal of a quick add. Nil while they are not known.
    private func savedFigures(_ item: MealItem, day: DayMeals) -> FoodFigures? {
        let nutrients: MealNutrients
        if item.isQuickAdd, let kcal = item.energyKcal {
            nutrients = MealNutrients(["energyKcal": kcal])
        } else if let macros = item.macros {
            if let meal = day.meals.first(where: { $0.items.count == 1 && $0.items[0].id == item.id }),
               meal.pending != true {
                nutrients = journalMealNutrients(meal.record)
            } else {
                nutrients = MealNutrients([
                    "energyKcal": macros.energyKcal, "proteinG": macros.proteinG,
                    "carbohydratesG": macros.carbohydratesG, "fatG": macros.fatG,
                ].compactMapValues { $0 })
            }
        } else {
            return nil
        }
        return FoodFigures(
            itemId: item.id, nutrients: nutrients, quantity: item.quantityG, cookingMethod: item.cookingMethod,
            measuredState: item.measuredState)
    }

    // MARK: - Menu and empty slot

    /// The slot menu (UIMenu): Enregistrer comme plat, Supprimer (asks first).
    private func menu(_ foods: [MealItem]) -> some View {
        let s = Strings.active
        return Menu {
            Button {
                saveDish(foods)
            } label: {
                Label(s.slotMenuSaveAsDish, systemImage: "fork.knife")
            }
            .disabled(!foods.contains { !$0.isQuickAdd })
            Divider()
            Button(role: .destructive) {
                isConfirmingDelete = true
            } label: {
                Label(s.mealSlotDelete(slot), systemImage: "trash")
            }
        } label: {
            Image(systemName: "ellipsis").pnBarMenuLabel()
        }
        .accessibilityLabel(s.mealSlotOptions(slot))
        .accessibilityIdentifier("meal-page-menu")
    }

    /// On today's empty slot, what it offers to copy from yesterday, as on Aujourd'hui.
    private func yesterdayOffers(_ today: DayMeals) -> [YesterdayOfferLine] {
        guard Calendar.current.isDate(date, inSameDayAs: currentDay.now) else { return [] }
        let yesterday = DayMeals(
            day: Calendar.current.date(byAdding: .day, value: -1, to: date) ?? date, journal: store,
            recognition: recognitionStore)
        return sameAsYesterday(today: today.records, yesterday: yesterday.records, slot: slot).map { offer in
            let foods = offer.meals.flatMap(\.items).map(\.label).joined(separator: " · ")
            let kcal = energySum(over: offer.meals)
            return YesterdayOfferLine(
                source: offer.source, title: Strings.active.slotFoodYesterdayOffer(offer),
                summary: "\(foods) · \(formatKcal(kcal.rounded, lang: lang, minimum: kcal.minimum))"
            ) { editor.copyYesterday(offer.meals, to: slot) }
        }
    }
}

/// A food's figures with what they were computed for: its weight, cooking and weighed state.
private struct FoodFigures: Equatable {
    let itemId: UUID
    let nutrients: MealNutrients
    let quantity: Double
    let cookingMethod: String
    let measuredState: String
}
