// SPDX-License-Identifier: MPL-2.0

import SwiftUI
import PocketNutritionCore

// One slot view (website#201): the same slot on Aujourd'hui and in the Journal. The header (name, kcal, "+",
// "•••"), the P/G/L line, then one row per food, whatever saved meal it came from. Tapping a food opens its
// sheet (`SlotFoodSheet`); swiping it left uncovers "Supprimer", and a full swipe deletes it, with an undo
// snackbar either way.

/// What a slot's controls do, supplied by the screen showing it.
struct SlotActions {
    /// The header's "+".
    let add: () -> Void
    let openCapture: (RecognitionEntry) -> Void
    let openFood: (MealItem) -> Void
    let deleteFood: (MealItem) -> Void
    /// The menu's "Enregistrer comme plat", with every food of the slot.
    let saveDish: ([MealItem]) -> Void
    /// The menu's "Supprimer", once confirmed.
    let deleteSlot: () -> Void
}

struct SlotSection: View {
    let slotSums: SlotSums
    let foods: [MealItem]
    /// The P/G/L line under the header (`showsMacros`, website#207).
    let showsMacros: Bool
    let captures: [RecognitionEntry]
    let openingCaptureId: String?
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
                SlotTitleLine(slot: slot, sums: sums)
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
                SlotFoodList(foods: foods, openFood: actions.openFood, deleteFood: actions.deleteFood)
            }
            ForEach(captures, id: \.localId) { entry in
                SlotCaptureRow(
                    entry: entry, isOpening: openingCaptureId == entry.localId, isDisabled: openingCaptureId != nil
                ) { actions.openCapture(entry) }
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
                Label(s.saveAsDish, systemImage: "fork.knife")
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
                .foregroundStyle(PnColor.inkDefault)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(s.mealSlotOptions(slot))
        .accessibilityIdentifier("slot-menu-\(slot.rawValue)")
    }
}

/// "P 37 g · G 78 g · L 14 g": whole grams, for a slot or a day.
struct SlotMacroLine: View {
    let sums: Sums

    var body: some View {
        let lang = LanguageSettings.shared.effective
        Text(figures: Strings.active.journalDayMacroSummary(
            protein: formatGroupedNumber(Double(sums.proteinG), lang: lang),
            carbs: formatGroupedNumber(Double(sums.carbohydratesG), lang: lang),
            fat: formatGroupedNumber(Double(sums.fatG), lang: lang)))
            .font(.caption)
            .foregroundStyle(PnColor.inkSoft)
    }
}

/// A slot's foods on one card, the same on Aujourd'hui, in the Journal and in the add screen's tray: tap a food
/// for its sheet, swipe it left to delete it. Under the card, while a food waits for its figures, the retry line
/// (`PendingRetryLine`).
struct SlotFoodList: View {
    let foods: [MealItem]
    let openFood: (MealItem) -> Void
    let deleteFood: (MealItem) -> Void

    @Environment(SlotFoodEditor.self) private var editor

    var body: some View {
        let s = Strings.active
        VStack(alignment: .leading, spacing: 6) {
            VStack(spacing: 0) {
                ForEach(Array(foods.enumerated()), id: \.element.id) { index, item in
                    if index > 0 { Divider().overlay(PnColor.inkLine).padding(.leading, 14) }
                    SwipeToDeleteRow(onDelete: { deleteFood(item) }) {
                        Button {
                            openFood(item)
                        } label: {
                            SlotFoodRow(item: item, state: editor.state(of: item.id))
                        }
                        .buttonStyle(.plain)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityAction(named: Text(s.slotFoodEditA11y)) { openFood(item) }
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
    let item: MealItem
    var state: SlotFoodEditor.FoodState = .saved

    var body: some View {
        let s = Strings.active
        let lang = LanguageSettings.shared.effective
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(item.label)
                    .font(.subheadline)
                    .foregroundStyle(PnColor.inkDefault)
                    .lineLimit(2)
                if !item.isAvailable {
                    Label(s.resultsUnavailable, systemImage: "exclamationmark.triangle")
                        .font(.caption)
                        .foregroundStyle(PnColor.onSoftBad)
                } else {
                    Text(item.isQuickAdd
                        ? s.quickAddNote
                        : s.journalFoodDetail(
                            quantity: roundHalfUp(item.quantityG), unit: item.portion?.unit ?? "g",
                            method: item.cookingMethod))
                        .font(.caption)
                        .foregroundStyle(PnColor.inkSoft)
                }
            }
            Spacer(minLength: 8)
            trailing(s, lang: lang)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(PnColor.surfaceCard)
        .contentShape(Rectangle())
    }
}

extension SlotFoodRow {
    /// The kcal, or where the figures stand: "calcul…" while asked, "à calculer" (cloud) when saved offline.
    @ViewBuilder
    fileprivate func trailing(_ s: any AppStrings, lang: String) -> some View {
        switch state {
        case .computing where item.ownEnergyKcal == nil:
            Text(s.slotFoodComputing).font(.subheadline).foregroundStyle(PnColor.inkSoft)
        case .toCompute:
            Label(s.slotFoodToCompute, systemImage: "icloud.slash")
                .font(.subheadline)
                .foregroundStyle(PnColor.inkSoft)
        default:
            if let energy = item.ownEnergyKcal {
                Text(figures: formatKcal(roundHalfUp(energy), lang: lang))
                    .font(.subheadline)
                    .foregroundStyle(PnColor.inkDefault)
                    .monospacedDigit()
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
}

/// A row that slides left to uncover "Supprimer": a tap on it deletes, and so does a swipe carried past
/// most of the row's width (a full swipe, as in Mail). A tap on the slid row closes it.
struct SwipeToDeleteRow<Content: View>: View {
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
                .foregroundStyle(PnColor.inkOnInverse)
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
                .foregroundStyle(PnColor.inkOnInverse)
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let undo {
                Button(Strings.active.slotFoodUndo, action: undo)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(PnColor.inkOnInverse)
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("snackbar-undo")
            }
        }
        .padding(.leading, 16)
        .padding(.trailing, 12)
        .padding(.vertical, undo == nil ? 12 : 2)
        .background(PnColor.brandLeafDeep, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .shadow(color: .black.opacity(0.15), radius: 8, y: 2)
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
        .onAppear { AccessibilityNotification.Announcement(message).post() }
    }
}
