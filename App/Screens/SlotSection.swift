// SPDX-License-Identifier: MPL-2.0

import SwiftUI
import PocketNutritionCore
import PocketNutritionStrings

// One slot view: the same slot on Aujourd'hui and in the Journal. The header (name, kcal, "+",
// "•••"), the P/G/L line, then one row per food, whatever saved meal it came from. Tapping the header opens the
// meal's page (`MealPageView`), tapping a food opens it with that food selected; swiping a food left uncovers
// "Supprimer", and a full swipe deletes it, with an undo snackbar either way.

/// What a slot's controls do, supplied by the screen showing it.
struct SlotActions {
    /// The header's "+".
    let add: () -> Void
    let openCapture: (RecognitionEntry) -> Void
    /// The meal's page: from the header (nil), or from a food, selected on it.
    let open: (MealItem?) -> Void
    let deleteFood: (MealItem) -> Void
    /// The menu's "Enregistrer comme plat", with every food of the slot.
    let saveDish: ([MealItem]) -> Void
    /// The menu's "Supprimer", once confirmed.
    let deleteSlot: () -> Void
}

struct SlotSection: View {
    @Environment(\.pnTheme) private var theme
    let slotSums: SlotSums
    let foods: [MealItem]
    /// The P/G/L line under the header (`showsMacros`).
    let showsMacros: Bool
    let captures: [RecognitionEntry]
    /// On an empty slot of Aujourd'hui, what it offers to copy from yesterday (`SlotEmptyCard`).
    var yesterdayOffers: [YesterdayOfferLine] = []
    let actions: SlotActions

    /// Waiting for the confirmation of the menu's "Supprimer".
    @State private var isConfirmingDelete = false

    private var slot: MealSlot { slotSums.slot }
    private var sums: Sums { slotSums.sums }

    var body: some View {
        let s = Strings.active
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                Button { actions.open(nil) } label: {
                    SlotTitleLine(slot: slot, sums: sums).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint(s.mealPageOpenA11y(slot))
                .accessibilityIdentifier("slot-open-\(slot.rawValue)")
                SlotAddButton(slot: slot, action: actions.add)
                if foods.isEmpty {
                    // The menu's room, kept empty so every slot's "+" sits in one column.
                    Color.clear.frame(width: 44, height: 44).accessibilityHidden(true)
                } else {
                    menu
                }
            }
            .frame(minHeight: 44)
            if sums.meals > 0 && showsMacros {
                SlotMacroLine(sums: sums).padding(.top, -8)
            }
            if foods.isEmpty {
                SlotEmptyCard(slot: slot, offers: yesterdayOffers)
            } else {
                SlotFoodList(foods: foods, editSlotFood: { actions.open($0) }, deleteFood: actions.deleteFood)
            }
            ForEach(captures, id: \.localId) { entry in
                SlotCaptureRow(entry: entry) { actions.openCapture(entry) }
            }
        }
        .padding(.top, 14)
        .alert(s.mealSlotDeleteConfirm(slot), isPresented: $isConfirmingDelete) {
            Button(s.slotMenuDeleteAction, role: .destructive, action: actions.deleteSlot)
            Button(s.slotMenuCancel, role: .cancel) {}
        } message: {
            Text(s.slotMenuDeleteBody)
        }
    }

    /// The slot menu (UIMenu): Enregistrer comme plat, Supprimer (asks first).
    private var menu: some View {
        let s = Strings.active
        return Menu {
            Button {
                actions.saveDish(foods)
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
            Image(systemName: "ellipsis")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(theme.foreground)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(s.mealSlotOptions(slot))
        .accessibilityIdentifier("slot-menu-\(slot.rawValue)")
    }
}

/// "P 37 g · G ≥ 78 g · L —": whole grams, for a slot or a day.
struct SlotMacroLine: View {
    @Environment(\.pnTheme) private var theme
    let sums: Sums

    var body: some View {
        let lang = LanguageSettings.shared.effective
        Text(figures: macroSummaryText(
            protein: sum(sums.proteinG, "proteinG"), carbs: sum(sums.carbohydratesG, "carbohydratesG"),
            fat: sum(sums.fatG, "fatG"), lang: lang))
            .font(.caption)
            .foregroundStyle(theme.foregroundSoft)
    }

    private func sum(_ grams: Int?, _ key: String) -> NutrientSum {
        NutrientSum(total: grams.map(Double.init), minimum: sums.minimum.contains(key))
    }
}

/// "Données incomplètes", under a food whose energy, protein, fat or carbohydrate is unknown.
struct IncompleteNote: View {
    @Environment(\.pnTheme) private var theme
    var body: some View {
        Text(Strings.active.resultsIncomplete)
            .font(.caption)
            .foregroundStyle(theme.foregroundSoft)
    }
}

/// A slot's foods on one card, the same on Aujourd'hui, in the Journal and on the meal's page: tap a food to open
/// it, swipe it left to delete it. On the page, the selected food is outlined and the others fade, and the foods
/// just added light up. Under the card, while a food waits for its figures, the retry line
/// (`PendingRetryLine`).
struct SlotFoodList: View {
    @Environment(\.pnTheme) private var theme
    let foods: [MealItem]
    let editSlotFood: (MealItem) -> Void
    let deleteFood: (MealItem) -> Void
    /// The meal page's selected food: outlined, the other rows faded.
    var selectedId: UUID? = nil
    /// The meal page's foods just added from the add screen: pale leaf, which the page fades out.
    var litIds: Set<UUID> = []

    @Environment(SlotFoodEditor.self) private var editor

    var body: some View {
        let s = Strings.active
        VStack(alignment: .leading, spacing: 6) {
            VStack(spacing: 0) {
                ForEach(Array(foods.enumerated()), id: \.element.id) { index, item in
                    if index > 0 { Divider().overlay(theme.hairline).padding(.leading, 14) }
                    SwipeToDeleteRow(onDelete: { deleteFood(item) }) {
                        Button {
                            editSlotFood(item)
                        } label: {
                            SlotFoodRow(item: item, state: editor.state(of: item.id))
                                .overlay {
                                    PnColor.brandLeaf.opacity(litIds.contains(item.id) ? 0.18 : 0)
                                        .allowsHitTesting(false)
                                }
                        }
                        .buttonStyle(.plain)
                    }
                    .opacity(selectedId == nil || selectedId == item.id ? 1 : 0.4)
                    .overlay {
                        if selectedId == item.id {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(PnColor.brandLeaf, lineWidth: 2)
                                .padding(2)
                                .allowsHitTesting(false)
                        }
                    }
                    .accessibilityAddTraits(selectedId == item.id ? .isSelected : [])
                    .accessibilityElement(children: .combine)
                    .accessibilityAction(named: Text(s.slotFoodsEditA11y)) { editSlotFood(item) }
                    .accessibilityAction(named: Text(s.journalDelete)) { deleteFood(item) }
                    .accessibilityIdentifier("slot-food-\(item.label)")
                }
            }
            .pnCard()
            if editor.showsRetryLine(for: foods.map(\.id)) {
                PendingRetryLine()
            }
        }
    }
}

/// One food of a slot: name, weight and cooking, and its own kcal when it was saved with it (per-food
/// `macros` in the record). Older meals show no kcal rather than a recomputed one; an unavailable food says so.
/// A food waiting for its figures says "calcul…", or "à calculer" when it was saved offline.
struct SlotFoodRow: View {
    @Environment(\.pnTheme) private var theme
    let item: MealItem
    var state: SlotFoodEditor.FoodState = .saved

    var body: some View {
        let s = Strings.active
        let lang = LanguageSettings.shared.effective
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(item.label)
                    .font(.subheadline)
                    .foregroundStyle(theme.foreground)
                    .lineLimit(2)
                if !item.isAvailable {
                    Label(s.resultsUnavailable, systemImage: "exclamationmark.triangle")
                        .font(.caption)
                        .foregroundStyle(theme.onBadSoft)
                } else {
                    Text(item.isQuickAdd
                        ? s.quickAddNote
                        : s.journalFoodDetail(
                            quantity: roundHalfUp(item.quantityG), unit: item.portion?.unit ?? "g",
                            method: item.cookingMethod))
                        .font(.caption)
                        .foregroundStyle(theme.foregroundSoft)
                    if item.hasIncompleteFigures { IncompleteNote() }
                }
            }
            Spacer(minLength: 8)
            trailing(s, lang: lang)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.cardBackground)
        .contentShape(Rectangle())
    }
}

extension SlotFoodRow {
    /// The kcal, or where the figures stand: "calcul…" while asked, "à calculer" (cloud) when saved offline.
    @ViewBuilder
    fileprivate func trailing(_ s: AppTexts, lang: String) -> some View {
        switch state {
        case .computing where item.ownEnergyKcal == nil:
            Text(s.slotFoodsComputing).font(.subheadline).foregroundStyle(theme.foregroundSoft)
        case .toCompute:
            Label(s.slotFoodsToCompute, systemImage: "icloud.slash")
                .font(.subheadline)
                .foregroundStyle(theme.foregroundSoft)
        default:
            if let energy = item.ownEnergyKcal {
                Text(figures: formatKcal(roundHalfUp(energy), lang: lang))
                    .font(.subheadline)
                    .foregroundStyle(theme.foreground)
                    .monospacedDigit()
            } else if item.isEnergyUnknown {
                Text(unknownFigure).font(.subheadline).foregroundStyle(theme.foregroundSoft)
            }
        }
    }
}

extension MealItem {
    /// The food's own energy: a quick add's typed figure, or its saved macros. Nil when unknown.
    var ownEnergyKcal: Double? {
        guard isAvailable else { return nil }
        return isQuickAdd ? energyKcal : macros?.energyKcal
    }

    /// The server answered and does not know this food's energy: "—", not "calcul…" nor nothing.
    var isEnergyUnknown: Bool { isAvailable && !isQuickAdd && macros != nil && macros?.energyKcal == nil }

    /// The note "Données incomplètes" (Core's `hasIncompleteFigures`).
    var hasIncompleteFigures: Bool { PocketNutritionCore.hasIncompleteFigures(record) }
}

/// A row that slides left to uncover "Supprimer": a tap on it deletes, and so does a swipe carried past
/// most of the row's width (a full swipe, as in Mail). A tap on the slid row closes it.
struct SwipeToDeleteRow<Content: View>: View {
    @Environment(\.pnTheme) private var theme
    let onDelete: () -> Void
    @ViewBuilder let content: () -> Content

    /// How far the row is pushed left: 0 at rest, `-deleteWidth` with "Supprimer" uncovered.
    @State private var offset: CGFloat = 0
    /// Where the row settled after the last swipe, which the next drag starts from.
    @State private var restingOffset: CGFloat = 0
    @State private var width: CGFloat = 0

    private static var deleteWidth: CGFloat { 96 }
    /// Past this share of the row's width, letting go deletes.
    private static var fullSwipe: CGFloat { 0.55 }

    var body: some View {
        content()
            .overlay {
                // While "Supprimer" shows, a tap on the row closes it instead of opening the food.
                if offset < 0 {
                    Color.clear.contentShape(Rectangle()).onTapGesture { settle(open: false) }
                }
            }
            .offset(x: offset)
            .background(alignment: .trailing) {
                if offset < 0 { deleteButton }
            }
            .clipped()
            .onGeometryChange(for: CGFloat.self, of: { $0.size.width }, action: { width = $0 })
            .onHorizontalSwipe(changed: dragged, ended: { released($0, velocity: $1) })
    }

    private var deleteButton: some View {
        Button(action: deleteNow) {
            Text(Strings.active.journalDelete)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(theme.inverseForeground)
                .lineLimit(1)
                .frame(width: Self.deleteWidth)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
                .background(PnColor.statusBad)
        }
        .buttonStyle(.plain)
        .frame(width: max(Self.deleteWidth, -offset))
        // The row's own VoiceOver action does the same: the uncovered button is not a second stop.
        .accessibilityHidden(true)
    }

    private func dragged(_ dx: CGFloat) {
        offset = min(0, max(-width, restingOffset + dx))
    }

    /// Deletes past the full-swipe mark, opens past half the button's width or on a quick flick to the left,
    /// closes otherwise.
    private func released(_ dx: CGFloat, velocity: CGFloat) {
        let travel = restingOffset + dx
        if width > 0, -travel > width * Self.fullSwipe {
            deleteNow()
        } else {
            settle(open: travel + velocity * 0.1 < -Self.deleteWidth / 2)
        }
    }

    private func deleteNow() {
        withAnimation(.snappy(duration: 0.2)) { offset = -width }
        onDelete()
        // The row goes with its food; if it is still here (the deletion needed a connection), it slides back.
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.5))
            settle(open: false)
        }
    }

    private func settle(open isOpen: Bool) {
        restingOffset = isOpen ? -Self.deleteWidth : 0
        withAnimation(.snappy(duration: 0.25)) { offset = restingOffset }
    }
}

/// The snackbar over the bottom of Aujourd'hui, the Journal and the add screen: what was just done and "Annuler"
/// (5 s), a change that could not be saved, or a plain notice ("Dictée effacée").
struct UndoSnackbar: View {
    @Environment(\.pnTheme) private var theme
    let message: String
    /// Nil for a plain snackbar, with no "Annuler".
    let undo: (() -> Void)?

    init(message: String, undo: (() -> Void)?) {
        self.message = message
        self.undo = undo
    }

    init(offer: SlotFoodEditor.UndoOffer, undo: @escaping () -> Void) {
        self.init(message: offer.message, undo: offer.canUndo ? undo : nil)
    }

    var body: some View {
        HStack(spacing: 12) {
            Text(message)
                .font(.subheadline)
                .foregroundStyle(theme.actionForeground)
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let undo {
                Button(Strings.active.slotFoodsUndo, action: undo)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(theme.actionForeground)
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("snackbar-undo")
            }
        }
        .padding(.leading, 16)
        .padding(.trailing, 12)
        .padding(.vertical, undo == nil ? 12 : 2)
        .background(theme.actionBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .shadow(color: .black.opacity(0.15), radius: 8, y: 2)
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
        .onAppear { AccessibilityNotification.Announcement(message).post() }
    }
}
