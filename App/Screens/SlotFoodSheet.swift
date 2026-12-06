// SPDX-License-Identifier: MPL-2.0

import SwiftUI
import PocketNutritionCore

/// One food of a slot, opened from Aujourd'hui, the Journal or the add screen's tray (website#201): its name and
/// kcal, the cooking pill and the portion ladder, the P/G/L line with where its figures stand, "OK", "Signaler",
/// and "Supprimer l'aliment". It has no slot control (website#221).
///
/// Every change is saved at once (`SlotFoodEditor`): after a short pause the food is saved and asked from the
/// server. "OK" only closes. The sheet follows the food by its id, so it stays on it when it is split out of an
/// older meal, and closes when it is deleted.
struct SlotFoodSheet: View {
    let itemId: UUID

    @Environment(SlotFoodEditor.self) private var editor

    @Environment(JournalStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    /// The food as the ladder and the pill edit it; read from the journal when the sheet opens.
    @State private var row: MealIngredient?
    @FocusState private var isWeightFocused: Bool
    @State private var isReportingFeedback = false

    private var item: MealItem? {
        store.meals.lazy.compactMap { $0.items.first { $0.id == itemId } }.first
    }

    var body: some View {
        Group {
            if let item {
                content(item)
            } else {
                Color.clear.onAppear { dismiss() }
            }
        }
        .background(PnColor.surfacePaper)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .onAppear {
            if row == nil, let item, !item.isQuickAdd {
                row = item.asMealIngredient(id: item.recordId)
            }
        }
    }

    private func content(_ item: MealItem) -> some View {
        let s = Strings.active
        return ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(item.label)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(PnColor.inkDefault)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 8)
                    if let energy = item.ownEnergyKcal {
                        Text(figures: formatKcal(roundHalfUp(energy), lang: LanguageSettings.shared.effective))
                            .font(.headline)
                            .foregroundStyle(PnColor.inkDefault)
                            .monospacedDigit()
                    }
                }
                if item.isQuickAdd {
                    Text(s.quickAddNote).font(.subheadline).foregroundStyle(PnColor.inkSoft)
                } else if let binding = rowBinding {
                    if !item.isAvailable {
                        Label(s.resultsUnavailable, systemImage: "exclamationmark.triangle")
                            .font(.caption)
                            .foregroundStyle(PnColor.onSoftBad)
                    }
                    CookingMethodPill(row: binding)
                    PortionLadder(row: binding, isValueFieldFocused: $isWeightFocused)
                }
                // A quick add is never asked about: nothing to compute, nothing to report.
                if !item.isQuickAdd { statusLine(item) }
                Button(s.rowConfirm) {
                    isWeightFocused = false
                    dismiss()
                }
                .buttonStyle(PrimaryButtonStyle())
                .padding(.top, 4)
                .accessibilityIdentifier("food-sheet-ok")
                if !item.isQuickAdd { reportButton }
                Button(role: .destructive) {
                    dismiss()
                    Task { await editor.delete(itemId) }
                } label: {
                    Text(s.slotFoodDelete)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(PnColor.statusBad)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("food-sheet-delete")
            }
            .padding(.horizontal, 20)
            .padding(.top, 24)
            .padding(.bottom, 16)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    /// "Signaler", the sheet's secondary action between "OK" and "Supprimer l'aliment" (website#205): it opens
    /// "Signaler une imprécision", as the add screen's rows offered it before a slot's foods moved to this sheet.
    private var reportButton: some View {
        Button {
            isReportingFeedback = true
        } label: {
            Label(Strings.active.ingredientReport, systemImage: "flag")
        }
        .buttonStyle(SecondaryButtonStyle())
        .accessibilityLabel(Strings.active.ingredientReportAria)
        .accessibilityIdentifier("food-sheet-report")
        .sheet(isPresented: $isReportingFeedback) {
            if let row { IngredientFeedbackSheet(row: row) }
        }
    }

    /// Every change of the ladder or the pill is the edit: it goes to the editor, which saves it.
    private var rowBinding: Binding<MealIngredient>? {
        guard let row else { return nil }
        return Binding(
            get: { self.row ?? row },
            set: { newRow in
                guard newRow != self.row else { return }
                self.row = newRow
                editor.edit(itemId, to: newRow)
            })
    }

    /// "P 6 g · G 70 g · L 1 g · enregistré", "· calcul…" while the server answers, or "à calculer" with the
    /// retry line under it, for a food saved without its figures. A change that could not be saved shows in the snackbar.
    @ViewBuilder
    private func statusLine(_ item: MealItem) -> some View {
        let s = Strings.active
        let state = editor.state(of: itemId)
        let word = switch state {
        case .saved: s.slotFoodSaved
        case .computing: s.slotFoodComputing
        case .toCompute: s.slotFoodToCompute
        }
        let macros = item.macros.map {
            s.journalDayMacroSummary(
                protein: "\(roundHalfUp($0.proteinG))", carbs: "\(roundHalfUp($0.carbohydratesG))",
                fat: "\(roundHalfUp($0.fatG))")
        }
        Text([macros, word].compactMap { $0 }.joined(separator: " · "))
            .font(.caption)
            .foregroundStyle(PnColor.inkSoft)
            .accessibilityIdentifier("food-sheet-status")
        if editor.showsRetryLine(for: [itemId]) {
            PendingRetryLine()
        }
    }
}
