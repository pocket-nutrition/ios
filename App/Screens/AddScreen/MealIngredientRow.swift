// SPDX-License-Identifier: MPL-2.0

import SwiftUI
import PocketNutritionCore

/// One row of the meal: collapsed to a name, a one-line portion summary and the weight until tapped
/// open, then the cooking pill, a remove button and the full portion ladder.
///
/// THE ACCORDION MATCHES THE SANDBOX (`docs/SPECIFICATION.md` §7.6–7.8), which this app's row used not
/// to: every ingredient used to show its full portion ladder at once, so composing a five-item meal
/// meant scrolling past five stepper rows to reach the sixth ingredient. Collapsed, a row is a single
/// line — name, `describeQuantity`'s own summary, the weight — and expanding it is `MealBuilderView`'s
/// `expandedItemId`, not local state, because only one row may be open at a time, same as the sandbox's
/// `expandedId`.
///
/// THE METHOD CHIPS ARE ALSO COLLAPSED, as they are in the sandbox. Seven always-visible chips per row
/// cost a horizontal scroller and most of the row's height while answering a question the user has
/// usually already answered — the API's `typicalState` gets the method right most of the time.
/// Collapsing them behind a pill that *states the current answer* trades a tap for the room the
/// weighed-state toggle needs, and that toggle is the more consequential of the two by a wide margin.
struct MealIngredientRow: View {
    @Environment(\.pnTheme) private var theme
    @Binding var row: MealIngredient
    /// The server could not compute this row (`available: false`): say so instead of letting the meal
    /// total read as if the row were 0 kcal. Removing it is the List's usual swipe.
    var isUnavailable = false
    /// The server answered without the row's energy, protein, fat or carbohydrate: "Données incomplètes".
    var isIncomplete = false
    /// The row's energy from the meal's last `POST /nutrition` answer, shown on its right (the tray,
    /// meal-logging topic 3). Nil while the answer is pending, for an unavailable row and a quick add.
    var kcal: Double?
    let isExpanded: Bool
    /// A tap on the header: opens this row (closing any other) or closes it.
    let onToggleExpand: () -> Void
    /// The open row's "OK": closes it, keeping what was set in it.
    let onConfirm: () -> Void
    /// Forwarded straight from `PortionLadder`'s own `onEditingChange` — see that type's doc comment.
    var onEditingWeightChange: (Bool) -> Void = { _ in }

    /// The weight field's focus, held here rather than in `PortionLadder` so that "OK" can put the
    /// keyboard away in the same tap that closes the row.
    @FocusState private var isWeightFocused: Bool

    /// Closed by default, same reasoning as the cooking pill's sheet: the report form is rare enough that it
    /// should cost a tap, not a permanent line in every open row.
    @State private var isReportingFeedback = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if isExpanded {
                expandedHeader
                if isUnavailable { unavailableNote } else if isIncomplete { IncompleteNote() }
                PortionLadder(row: $row, onEditingChange: onEditingWeightChange, isValueFieldFocused: $isWeightFocused)
                feedbackFooter
                confirmButton
            } else {
                collapsedRow
            }
        }
        .padding(.vertical, 6)
        .sheet(isPresented: $isReportingFeedback) { IngredientFeedbackSheet(row: row).pnSheet() }
    }

    // MARK: - Collapsed

    /// "Saumon" / "130 g · rôti" / "233 kcal" ⌄, as the tray's rows are drawn (meal-logging topic 3). The
    /// whole closed row opens it.
    private var collapsedRow: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(row.label)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(theme.foreground)
                    .lineLimit(1)
                if isUnavailable {
                    unavailableNote
                } else {
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(theme.foregroundSoft)
                        .lineLimit(1)
                    if isIncomplete { IncompleteNote() }
                }
            }
            Spacer(minLength: 8)
            kcalText(weight: .regular)
            chevron(up: false)
        }
        // Only the closed row and the open row's header take this tap: a finger missing a stepper inside
        // an open row must not fold it away.
        .contentShape(Rectangle())
        .onTapGesture { onToggleExpand() }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityValue(Strings.active.rowCollapsed)
    }

    /// "130 g · rôti": the weight in its unit, then the cooking method unless the food is eaten raw.
    private var detail: String {
        let lang = LanguageSettings.shared.effective
        let weight = "\(formatNumber(row.quantity, lang: lang)) \(row.displayUnit == "ml" ? "mL" : "g")"
        guard !row.cookingMethod.isEmpty, row.cookingMethod != "raw", !row.isIndustrialProduct else { return weight }
        return weight + " · " + Strings.active.cookingMethod(row.cookingMethod).lowercased()
    }

    @ViewBuilder
    private func kcalText(weight: Font.Weight) -> some View {
        if let kcal, !isUnavailable {
            Text(figures: formatKcal(roundHalfUp(kcal), lang: LanguageSettings.shared.effective))
                .font(.subheadline.weight(weight))
                .foregroundStyle(theme.foreground)
                .monospacedDigit()
        } else if isIncomplete {
            Text(unknownFigure).font(.subheadline.weight(weight)).foregroundStyle(theme.foregroundSoft)
        }
    }

    /// Down on a closed row, up on the open one: says the row opens, and how to close it.
    private func chevron(up: Bool) -> some View {
        Image(systemName: up ? "chevron.up" : "chevron.down")
            .font(.footnote.weight(.semibold))
            .foregroundStyle(theme.foregroundSoft)
            .accessibilityHidden(true)
    }

    /// "OK" at the bottom of the open row (`proposals/meal-logging.md`, topic 3, "Closing an open row"):
    /// closes the row and, when the weight is being typed, the keyboard too. It saves nothing: the row's
    /// values are already the dish's, and "Enregistrer le plat" stays the one action that writes it. `.buttonStyle(.plain)` keeps the List row from swallowing the tap.
    private var confirmButton: some View {
        Button {
            isWeightFocused = false
            onConfirm()
        } label: {
            Text(Strings.active.rowConfirm)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(theme.onOkSoft)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(theme.okSoft)
                .clipShape(RoundedRectangle(cornerRadius: PnRadius.small))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Strings.active.rowConfirmA11y)
    }

    /// contract: results.unavailable.
    private var unavailableNote: some View {
        Label(Strings.active.resultsUnavailable, systemImage: "exclamationmark.triangle")
            .font(.caption2)
            .foregroundStyle(theme.onBadSoft)
    }

    // MARK: - Expanded

    /// The name and an up chevron, then the cooking pill on its own line, as in the validated mockup
    /// ("Ajouter · repas en cours"). The name line is the header: tapping it closes the row. Always
    /// stacked now: a long Open Food Facts name wraps beside the chevron, not beside a floating pill.
    /// Removing an open row is still the List's swipe.
    private var expandedHeader: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(row.label)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(theme.foreground)
                Spacer(minLength: 0)
                kcalText(weight: .semibold)
                chevron(up: true)
            }
            .contentShape(Rectangle())
            .onTapGesture { onToggleExpand() }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityValue(Strings.active.rowExpanded)
            CookingMethodPill(row: $row)
        }
        .padding(.bottom, 4)
    }

    // MARK: - Feedback

    /// A discreet trailing link, not a full-width button: reporting an imprecision is rare next to
    /// changing the method or the weight, and this row already has three tap targets fighting the
    /// outer `onTapGesture` — the sandbox's own footer button is the same size of afterthought.
    private var feedbackFooter: some View {
        HStack {
            Spacer()
            Button {
                isReportingFeedback = true
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "flag")
                        .font(.caption2)
                    Text(Strings.active.ingredientCardReport)
                        .font(.caption)
                }
                .foregroundStyle(theme.foregroundSoft)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Strings.active.ingredientCardReportAria)
        }
    }
}
