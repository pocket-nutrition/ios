// SPDX-License-Identifier: MPL-2.0

import SwiftUI
import PocketNutritionCore

/// The slot, live, at the bottom of the add screen (the owner's "live view of the slot"):
/// what the slot of that day holds now, including what was just added. Nothing waits for a save.
///
/// The last add's strip (`AddStripView`) alone while it is open; once its "OK" closes it, "Déjeuner · 3 aliments",
/// the slot's kcal and P/G/L, and "+ 1 en calcul…" (or "+ 1 à calculer" offline) for foods still waiting for their
/// figures, which the total leaves out; "Terminé" on the right closes the screen. It does not pull up (proposal E):
/// the slot's foods are on the meal's page under this screen, which "Terminé" goes back to.
extension MealBuilderView {

    /// The slot's sums (`day-slot-totals`) and whether they print P/G/L (`showsMacros`), as its header on
    /// Aujourd'hui does.
    private var slotSums: (sums: Sums?, showsMacros: Bool) {
        let day = DayMeals(day: day, journal: store, recognition: recognitionStore)
        return (day.sums.slots.first { $0.slot == slot }?.sums, day.showsMacros(in: slot))
    }

    // MARK: - Collapsed

    var collapsedSlotTray: some View {
        VStack(alignment: .leading, spacing: 6) {
            if strip.isShown {
                AddStripView(
                    foods: stripFoods, strip: $strip, isWeightFocused: $isStripWeightFocused,
                    onUndo: stripUndo, onDone: closeStrip)
                    .id(strip.foodIds)
            } else {
                slotSummary
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 14)
        .padding(.bottom, 12)
        .background(
            UnevenRoundedRectangle(topLeadingRadius: 22, topTrailingRadius: 22, style: .continuous)
                .fill(theme.cardBackground)
                .shadow(color: .black.opacity(0.08), radius: 12, y: -2)
                .ignoresSafeArea(edges: .bottom))
        .animation(.easeOut(duration: 0.2), value: isStripWeightFocused)
    }

    /// "Annuler" for a food just added; none for a food already in the slot, loaded by a tap on its ✓.
    private var stripUndo: (() -> Void)? {
        guard lastAddPatch != nil else { return nil }
        return { undoLastAdd() }
    }

    /// The strip's foods as the slot holds them now, in the order they were added.
    private var stripFoods: [MealItem] {
        let foods = slotFoods
        return strip.foodIds.compactMap { id in foods.first { $0.recordId == id } }
    }

    /// "Déjeuner · 3 aliments", then the figure beside "Terminé".
    @ViewBuilder
    private var slotSummary: some View {
        let t = Strings.active
        // As in dish mode: the summary over the whole width, then the figure beside the button. The button keeps
        // its own width; the figure gives way first on a 375 pt phone.
        Text(t.addScreenTraySummary(slot: t.mealSlotName(slot), count: slotFoods.count))
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .font(.subheadline)
            .foregroundStyle(theme.foregroundSoft)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityIdentifier("tray-summary")
        HStack(alignment: .center, spacing: 12) {
            slotFigure
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("tray-figure")
            // Everything is saved already: "Terminé" only says so and closes, as "Fermer" does.
            Button { dismiss() } label: {
                Text(t.addScreenDone).lineLimit(1).padding(.horizontal, 20)
            }
            .buttonStyle(PrimaryButtonStyle())
            .fixedSize()
            .accessibilityIdentifier("tray-done")
        }
    }

    /// "583 kcal" in the serif, then "+ 1 en calcul…", and "P 37 g · G 78 g · L 14 g" under it.
    private var slotFigure: some View {
        let lang = LanguageSettings.shared.effective
        let (sums, showsMacros) = slotSums
        return VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(figures: sums.map {
                    formatWhole($0.energyKcal, lang: lang, minimum: $0.minimum.contains("energyKcal"))
                } ?? formatWhole(0, lang: lang))
                    .font(.system(.title, design: .serif))
                    .foregroundStyle(theme.foreground)
                    .monospacedDigit()
                Text("kcal")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(theme.foreground)
                if let waiting = waitingLine {
                    Text(waiting)
                        .font(.subheadline)
                        .foregroundStyle(theme.foregroundSoft)
                }
            }
            // Typed calorie figures and foods still "en calcul…": no macros known, never "P 0 g".
            if let sums, sums.meals > 0, showsMacros {
                SlotMacroLine(sums: sums)
            }
        }
    }

    /// "+ 1 en calcul…" while some of the slot's foods are being asked, "+ 1 à calculer" when they were saved
    /// offline; nil when every food has its figures.
    private var waitingLine: String? {
        let states = slotFoods.filter { $0.ownEnergyKcal == nil && $0.isAvailable }.map { editor.state(of: $0.id) }
        let computing = states.filter { $0 == .computing }.count
        let toCompute = states.filter { $0 == .toCompute }.count
        if computing > 0 { return Strings.active.slotFoodsTrayComputing(computing + toCompute) }
        if toCompute > 0 { return Strings.active.slotFoodsTrayToCompute(toCompute) }
        return nil
    }
}
