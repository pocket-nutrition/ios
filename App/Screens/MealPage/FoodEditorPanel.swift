// SPDX-License-Identifier: MPL-2.0

import SwiftUI
import PocketNutritionCore

/// The selected food's editor, docked at the bottom of the meal's page (proposal E): always at the same place,
/// not modal, no scrim. Its name and kcal, the cooking pill (the Cuisson sheet over the page), the portion ladder,
/// the status line, "OK", then "Signaler" and "Supprimer". A quick add has only its note, "OK" and "Supprimer".
///
/// The page owns the row being edited, so its summary follows the weight live; every change of the pill or the
/// ladder goes to the editor (`SlotFoodEditor.edit`), which saves it, as the food's sheet did.
struct FoodEditorPanel: View {
    @Environment(\.pnTheme) private var theme
    let item: MealItem
    /// The food as the ladder and the pill edit it. Nil for a quick add.
    @Binding var row: MealIngredient?
    /// The kcal shown beside the name: live while the weight changes, nil until known.
    let kcal: Int?
    let onClose: () -> Void

    @Environment(SlotFoodEditor.self) private var editor
    @FocusState private var isWeightFocused: Bool
    @State private var isReportingFeedback = false

    var body: some View {
        let s = Strings.active
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(item.label)
                    .font(.headline)
                    .foregroundStyle(theme.foreground)
                    .lineLimit(2)
                Spacer(minLength: 8)
                if let kcal {
                    Text(figures: formatKcal(kcal, lang: LanguageSettings.shared.effective))
                        .font(.headline)
                        .foregroundStyle(theme.foreground)
                        .monospacedDigit()
                } else if item.isEnergyUnknown {
                    Text(unknownFigure).font(.headline).foregroundStyle(theme.foregroundSoft)
                }
            }
            if item.isQuickAdd {
                Text(s.quickAddNote).font(.subheadline).foregroundStyle(theme.foregroundSoft)
            } else if let binding = rowBinding {
                if !item.isAvailable {
                    Label(s.resultsUnavailable, systemImage: "exclamationmark.triangle")
                        .font(.caption)
                        .foregroundStyle(theme.onBadSoft)
                } else if item.hasIncompleteFigures {
                    IncompleteNote()
                }
                CookingMethodPill(row: binding)
                PortionLadder(row: binding, isValueFieldFocused: $isWeightFocused)
                statusLine
            }
            Button(s.rowConfirm) {
                isWeightFocused = false
                onClose()
            }
            .buttonStyle(PrimaryButtonStyle())
            .accessibilityLabel(s.rowConfirmA11y)
            .accessibilityIdentifier("food-panel-ok")
            HStack {
                if !item.isQuickAdd {
                    Button {
                        isReportingFeedback = true
                    } label: {
                        Label(s.ingredientCardReport, systemImage: "flag")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(theme.tint)
                            .frame(minHeight: 44)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(s.ingredientCardReportAria)
                    .accessibilityIdentifier("food-panel-report")
                }
                Spacer()
                Button(role: .destructive) {
                    let id = item.id
                    onClose()
                    Task { await editor.delete(id) }
                } label: {
                    Text(s.slotFoodsDeleteFood)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(theme.danger)
                        .frame(minHeight: 44)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("food-panel-delete")
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 18)
        .padding(.bottom, 4)
        .background(
            UnevenRoundedRectangle(topLeadingRadius: 22, topTrailingRadius: 22, style: .continuous)
                .fill(theme.cardBackground)
                .shadow(color: .black.opacity(0.08), radius: 12, y: -2)
                .ignoresSafeArea(edges: .bottom))
        .sheet(isPresented: $isReportingFeedback) {
            if let row { IngredientFeedbackSheet(row: row).pnSheet() }
        }
    }

    /// Every change of the ladder or the pill is the edit: it goes to the editor, which saves it.
    private var rowBinding: Binding<MealIngredient>? {
        guard let current = row else { return nil }
        return Binding(
            get: { row ?? current },
            set: { newRow in
                guard newRow != row else { return }
                row = newRow
                editor.edit(item.id, to: newRow)
            })
    }

    /// "enregistré", "calcul…" while the server answers, or "à calculer" with the retry line under it. The
    /// figures themselves are in the summary at the top of the page.
    @ViewBuilder
    private var statusLine: some View {
        let s = Strings.active
        let word = switch editor.state(of: item.id) {
        case .saved: s.slotFoodsSaved
        case .computing: s.slotFoodsComputing
        case .toCompute: s.slotFoodsToCompute
        }
        Text(word)
            .font(.caption)
            .foregroundStyle(theme.foregroundSoft)
            .accessibilityIdentifier("food-panel-status")
        if editor.showsRetryLine(for: [item.id]) {
            PendingRetryLine()
        }
    }
}
