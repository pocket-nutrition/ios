// SPDX-License-Identifier: MPL-2.0

import SwiftUI
import PocketNutritionCore

/// The last add, at the top of the add screen's slot bar (variant D+1):
///
/// ```
/// Pizza margherita · 480 kcal          Annuler
/// [ Demi ][ 1 Part ][ Double ]
/// [ − ][        200 g ✏️        ][ + ]
/// [               OK               ]
/// ```
///
/// While it is open it stands in for the bar's summary and "Terminé". Its "OK" only closes it, since
/// every change is already saved; so do the next add, a new search, and its food leaving the slot (`AddStrip`).
///
/// The ladder and the weight row are the food sheet's `PortionLadder`, unchanged, and every change goes to the same
/// writer (`SlotFoodEditor.edit`), so the two places cannot drift apart. The kcal is live: from the food's last
/// figures, scaled to the weight on screen (`AddStrip.kcal(at:)`), until the server answers for the new weight.
/// While the weight is typed, the ladder and the steps fold away (as in the sheet), "Annuler" and the strip's "OK"
/// hide, and the ladder's own "OK" sits right of the field: never two on screen. The screen keeps only this strip
/// above the keyboard.
///
/// A food added without its figures (offline, or the server out of reach) shows the retry line under the first
/// line, as under its slot.
///
/// Several foods added at once (a recipe, a dish, a dictation) show the first line only, with their summed kcal:
/// a portion ladder means nothing for several foods, whose own settings are on the meal's page. So does a quick
/// add, which has no portion.
struct AddStripView: View {
    @Environment(\.pnTheme) private var theme
    /// The strip's foods as the slot holds them now, in the order they were added.
    let foods: [MealItem]
    @Binding var strip: AddStrip
    var isWeightFocused: FocusState<Bool>.Binding
    /// "Annuler": takes the last add back. Nil when the strip shows a food already in the slot (a tap on a ✓),
    /// since nothing was just added.
    let onUndo: (() -> Void)?
    /// The strip's "OK": closes it.
    let onDone: () -> Void

    @Environment(SlotFoodEditor.self) private var editor
    /// The one food as the ladder edits it; read from the journal when the strip appears. The view is keyed by
    /// the add, so the next add starts from its own food.
    @State private var row: MealIngredient?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            firstLine
            if !isWeightFocused.wrappedValue, editor.showsRetryLine(for: foods.map(\.id)) {
                PendingRetryLine()
            }
            if let binding = rowBinding {
                PortionLadder(row: binding, isValueFieldFocused: isWeightFocused) {
                    isWeightFocused.wrappedValue = false
                }
            }
            if !isWeightFocused.wrappedValue {
                Button(action: onDone) {
                    Text(Strings.active.rowConfirm).lineLimit(1)
                }
                .buttonStyle(PrimaryButtonStyle())
                .accessibilityIdentifier("add-strip-ok")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Strings.active.addScreenLastAdded)
        .accessibilityIdentifier("add-strip")
        .onAppear {
            if row == nil, let food = editableFood { row = food.asMealIngredient(id: food.recordId) }
        }
        // The food's own figures, each time the server answers, are what the live kcal scales from.
        .onChange(of: figures, initial: true) { _, figures in
            if let figures { strip.figuresArrived(kcal: figures.kcal, quantity: figures.quantity) }
        }
        // Changed elsewhere (its sheet, from a ticked row): once that change is saved, the strip shows it too.
        .onChange(of: editableFood) { _, food in
            guard let food, let row, !isWeightFocused.wrappedValue, editor.state(of: food.id) == .saved,
                  row.quantity != food.quantityG || row.cookingMethod != food.cookingMethod
                    || row.measuredState != food.measuredState
            else { return }
            self.row = food.asMealIngredient(id: food.recordId)
        }
    }

    /// "Pizza margherita · 480 kcal", "calcul…" in place of the kcal until the first answer, then "Annuler".
    private var firstLine: some View {
        HStack(alignment: .center, spacing: 12) {
            Text(figures: [title, kcalText].compactMap { $0 }.joined(separator: " · "))
                .font(.subheadline.weight(.medium))
                .foregroundStyle(theme.foreground)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityIdentifier("add-strip-title")
            if !isWeightFocused.wrappedValue, let onUndo {
                Button(Strings.active.slotFoodsUndo, action: onUndo)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(theme.tint)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                    .accessibilityIdentifier("add-strip-undo")
            }
        }
    }

    /// The food the ladder edits: the strip's one food, unless it is a quick add.
    private var editableFood: MealItem? {
        guard strip.food != nil, foods.count == 1, let food = foods.first, !food.isQuickAdd else { return nil }
        return food
    }

    /// A quick add's label is already its kcal ("350 kcal"): it reads "Saisi manuellement · 350 kcal", as its row does.
    private var title: String {
        guard foods.count == 1 else { return Strings.active.slotFoodsAdded(foods.count) }
        return foods[0].isQuickAdd ? Strings.active.quickAddNote : foods[0].label
    }

    /// The live kcal, or where the figures stand ("calcul…", "à calculer") while there are none; nothing for a
    /// food the server could not compute.
    private var kcalText: String? {
        let lang = LanguageSettings.shared.effective
        let states = foods.map { editor.state(of: $0.id) }
        if let row, editableFood != nil {
            if let kcal = strip.kcal(at: row.quantity) { return formatKcal(kcal, lang: lang) }
        } else if foods.contains(where: \.isAvailable) {
            let isAwaiting = zip(foods, states).contains { food, state in
                food.isAvailable && food.ownEnergyKcal == nil && state != .saved
            }
            if let kcal = AddStrip.totalKcal(foods.map(\.ownEnergyKcal), isAwaiting: isAwaiting) {
                return formatKcal(kcal.rounded, lang: lang, minimum: kcal.minimum)
            }
        }
        if states.contains(.computing) { return Strings.active.slotFoodsComputing }
        if states.contains(.toCompute) { return Strings.active.slotFoodsToCompute }
        return foods.contains(where: \.isEnergyUnknown) ? unknownFigure : nil
    }

    /// The one food's figures and the weight they are for.
    private var figures: Figures? {
        guard let food = editableFood, let kcal = food.ownEnergyKcal else { return nil }
        return Figures(kcal: kcal, quantity: food.quantityG)
    }

    private struct Figures: Equatable {
        let kcal: Double
        let quantity: Double
    }

    /// Every change of the ladder or the weight is the edit: it goes to the editor, which saves it.
    private var rowBinding: Binding<MealIngredient>? {
        guard let row, let food = editableFood else { return nil }
        return Binding(
            get: { self.row ?? row },
            set: { newRow in
                guard newRow != self.row else { return }
                self.row = newRow
                editor.edit(food.id, to: newRow)
            })
    }
}
