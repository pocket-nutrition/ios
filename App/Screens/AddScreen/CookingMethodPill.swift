// SPDX-License-Identifier: MPL-2.0

import SwiftUI
import PocketNutritionCore

/// A food's cooking method, collapsed behind a pill that states the current answer, and the sheet that
/// changes it: the add screen's open row and a slot food's sheet both use it.
struct CookingMethodPill: View {
    @Environment(\.pnTheme) private var theme
    @Binding var row: MealIngredient

    /// Closed by default: the pill's whole purpose is that the row is short until you ask it not to be.
    @State private var isPickingMethod = false

    var body: some View {
        methodPill
            .sheet(isPresented: $isPickingMethod) { methodSheet.pnSheet() }
    }

    // MARK: - The pill

    /// States the current answer rather than being a bare disclosure arrow — "🔥 Grillé (pesé après
    /// cuisson)". A chevron alone would hide two decisions that change the numbers, and the point of
    /// collapsing is to save room, not to save the user from knowing.
    ///
    /// Absent entirely for an Open Food Facts product: the backend always analyses it at its own
    /// values regardless of cooking method, so there is no cooking-method state worth showing.
    @ViewBuilder
    private var methodPill: some View {
        if row.isIndustrialProduct {
            EmptyView()
        } else {
            realMethodPill
        }
    }

    private var realMethodPill: some View {
        Button {
            isPickingMethod = true
        } label: {
            HStack(spacing: 4) {
                Text(pillText)
                    .font(.caption.weight(.semibold))
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption2.weight(.semibold))
            }
            .padding(.horizontal, 10).padding(.vertical, 6)
            .background(pillBackground)
            .foregroundStyle(pillForeground)
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Strings.active.ingredientCardChangeCooking)
        .accessibilityValue(pillText)
    }

    private var pillText: String {
        let method = PnCooking.methods.first { $0.id == row.cookingMethod }
        let emoji = row.cookingMethod == "raw" ? "🌿" : (method?.emoji ?? "🍲")
        let label = Strings.active.cookingMethod(row.cookingMethod)
        // The weighed state is only meaningful once something has been cooked: a raw weight of a raw
        // food is the same number either way, so appending "(pesé avant cuisson)" there would be noise
        // dressed as information. The sandbox makes the same call.
        guard row.cookingMethod != "raw" else { return "\(emoji) \(label)" }
        return "\(emoji) \(label) \(Strings.active.weighedInline(measuredState: row.measuredState))"
    }

    private var pillBackground: Color {
        PnCooking.methods.first { $0.id == row.cookingMethod }?.soft(in: theme) ?? theme.surfaceSoft
    }

    private var pillForeground: Color {
        PnCooking.methods.first { $0.id == row.cookingMethod }?.onSoft(in: theme) ?? theme.foregroundSoft
    }

    // MARK: - The bottom sheet

    /// The method picker that replaces the sandbox's drag-between-lanes, and replaces this row's own
    /// former inline chip-scroller: a sheet gives the seven options and the weighed-state toggle a full
    /// screen width instead of squeezing both into whatever room the row had left.
    ///
    /// Selecting a row runs `applyMethodChange`, so the weight follows the method: switch a grilled row
    /// to raw and the grams move back to the raw equivalent. That is the corpus function,
    /// vector-verified, rather than arithmetic repeated here. The sheet stays open after a tap — closing
    /// it is a separate, deliberate action — because the weighed-state toggle below the list is often the
    /// next thing to check, and dismissing on every method tap would cost a re-open for that.
    ///
    /// No generic "cuit (générique)" row: Knowledge now names a specific method for every ingredient, and
    /// `asMealRow`'s own fallback defaults to "grilled" rather than that retired bucket, so a row's
    /// `cookingMethod` is always one of `PnCooking.methods` here.
    private var methodSheet: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(PnCooking.methods) { method in
                        let selected = method.id == row.cookingMethod
                        methodOptionRow(
                            emoji: method.emoji,
                            label: Strings.active.cookingMethod(method.id),
                            subtitle: yieldHint(for: method.id),
                            selected: selected
                        ) {
                            row = applyMethodChange(row, to: method.id)
                        }
                    }
                }

                // Whether the weight is a pre- or post-cooking measurement. The copy deck calls this
                // "the most consequential control in the UI": it is the only control in the product
                // that can be wrong by 15–40% while every screen still looks correct. Listed as two
                // rows rather than the two side-by-side capsules this used to be, so it reads the same
                // way as the method list above it instead of switching shape halfway down the sheet.
                // Hidden for raw rows, where there is nothing to convert and the question has no answer,
                // and when Knowledge has no yield for the food: the grams could not be
                // converted, so offering the choice would only pretend to.
                if row.cookingMethod != "raw",
                   resolveYield(row.yieldFactors, method: row.cookingMethod) != nil {
                    Section(Strings.active.ingredientCardWeighedLabel) {
                        methodOptionRow(
                            emoji: "🌿",
                            label: Strings.active.measuredStateBeforeLong,
                            selected: row.measuredState == "raw"
                        ) {
                            row = switchMeasuredState(row, to: "raw")
                        }
                        methodOptionRow(
                            emoji: "🍽️",
                            label: Strings.active.measuredStateAfterLong,
                            selected: row.measuredState == "cooked"
                        ) {
                            row = switchMeasuredState(row, to: "cooked")
                        }
                    }
                }
            }
            .navigationTitle(Strings.active.mealBuilderCooking)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(Strings.active.aboutClose) { isPickingMethod = false }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    /// Why the weight moves when this method is chosen — "Cet aliment pèse 2,4x plus lourd une fois
    /// cuit" for rice, which gains water as it boils, or the "moins lourd" counterpart for a food that
    /// loses moisture, like grilled meat. Answers the question the picker itself cannot: which of these
    /// six is worth tapping.
    ///
    /// Goes through `resolveYieldFactor`, the same corpus function `applyMethodChange` uses, rather than
    /// reading `yieldFactors` directly — so this always describes the ratio that will actually apply,
    /// generic-`cooked`-key fallback included. Nil rather than "1x" when Knowledge has no data at all:
    /// a fabricated "no change" reads as a measured fact, and the corpus does not invent yields.
    ///
    /// A factor borrowed from a neighbouring method (`resolveYield`'s `estimated`) reads "≈2,2x".
    private func yieldHint(for methodId: String) -> String? {
        guard let resolved = resolveYield(row.yieldFactors, method: methodId), resolved.factor != 1 else {
            return nil
        }
        let factor = resolved.factor
        let ratio = factor > 1 ? factor : 1 / factor
        let lang = LanguageSettings.shared.effective
        let number = formatNumber((ratio * 10).rounded() / 10, lang: lang)
        let display = resolved.estimated ? "≈\(number)" : number
        return Strings.active.yieldHint(display: display, heavier: factor > 1)
    }

    /// One row of the sheet's method (or weighed-state) list: emoji, label, an optional yield subtitle,
    /// and a trailing checkmark when it is the current answer — the sheet's equivalent of the collapsed
    /// chip's fill colour.
    ///
    /// `.contentShape(Rectangle())` on the full-width HStack, not just the two `Text`s inside it,
    /// because a plain SwiftUI `Button` without a background otherwise hit-tests only the glyphs
    /// themselves: the `Spacer` and the blank trailing space on an unselected row (no checkmark to
    /// fill it) registered no tap at all, so "tap the row" worked only if the row happened to be the
    /// selected one or the finger landed on the label text exactly.
    private func methodOptionRow(
        emoji: String,
        label: String,
        subtitle: String? = nil,
        selected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Text(emoji)
                VStack(alignment: .leading, spacing: 2) {
                    Text(label).foregroundStyle(theme.foreground)
                    if let subtitle {
                        Text(subtitle)
                            .font(.caption2)
                            .foregroundStyle(theme.foregroundSoft)
                    }
                }
                Spacer()
                if selected {
                    Image(systemName: "checkmark")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(theme.tint)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // aria-pressed's equivalent: without it VoiceOver reads every row and never says which is on.
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }
}
