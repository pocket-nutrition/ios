// SPDX-License-Identifier: MPL-2.0

import SwiftUI
import PocketNutritionCore

/// The slot, live, at the bottom of the add screen (website#201 part C, the owner's "live view of the slot"):
/// what the slot of that day holds now, including what was just added. Nothing waits for a save.
///
/// Collapsed: the last add's strip (`AddStripView`, website#211) alone while it is open (website#223); once its
/// "OK" closes it, "Déjeuner · 3 aliments ⌃", the slot's kcal and P/G/L, and "+ 1 en calcul…" (or "+ 1 à
/// calculer" offline) for foods still waiting for their figures, which the total leaves out; "Terminé" on the
/// right closes the screen. Pulled up: "Mon déjeuner", the slot's rows as Aujourd'hui and the Journal show them
/// (tap for the food's sheet, swipe to delete with "Annuler"), and the slot's total. "Réduire" is its only
/// button: it is a look at the slot, and one tap down brings "Terminé" back.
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
            handle.frame(maxWidth: .infinity)
            if strip.isShown {
                AddStripView(
                    foods: stripFoods, strip: $strip, isWeightFocused: $isStripWeightFocused, onUndo: undoLastAdd,
                    onDone: closeStrip)
                    .id(strip.foodIds)
            } else {
                slotSummary
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 12)
        .background(
            UnevenRoundedRectangle(topLeadingRadius: 22, topTrailingRadius: 22, style: .continuous)
                .fill(PnColor.surfaceCard)
                .shadow(color: .black.opacity(0.08), radius: 12, y: -2)
                .ignoresSafeArea(edges: .bottom))
        .gesture(DragGesture(minimumDistance: 12).onEnded { value in
            if value.translation.height < -24 { tray.expand(rowCount: slotFoods.count) }
        })
        .animation(.easeOut(duration: 0.2), value: isStripWeightFocused)
    }

    /// The strip's foods as the slot holds them now, in the order they were added.
    private var stripFoods: [MealItem] {
        let foods = slotFoods
        return strip.foodIds.compactMap { id in foods.first { $0.recordId == id } }
    }

    /// "Déjeuner · 3 aliments ⌃", then the figure beside "Terminé".
    @ViewBuilder
    private var slotSummary: some View {
        let t = Strings.active
        // As in dish mode: the summary over the whole width, then the figure beside the button. The button keeps
        // its own width; the figure gives way first on a 375 pt phone.
        Button(action: expandTray) {
            HStack(spacing: 6) {
                Text(t.addTraySummary(slot, count: slotFoods.count))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .font(.subheadline)
                    .foregroundStyle(PnColor.inkSoft)
                Image(systemName: "chevron.up")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(PnColor.inkSoft)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint(t.addTrayExpandA11y)
        .accessibilityIdentifier("tray-summary")
        HStack(alignment: .center, spacing: 12) {
            Button(action: expandTray) {
                slotFigure
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityHint(t.addTrayExpandA11y)
            .accessibilityIdentifier("tray-figure")
            // Everything is saved already: "Terminé" only says so and closes, as "Fermer" does (website#204).
            Button { dismiss() } label: {
                Text(t.addDone).lineLimit(1).padding(.horizontal, 20)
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
                Text(formatGroupedNumber(Double(sums?.energyKcal ?? 0), lang: lang))
                    .font(.system(.title, design: .serif))
                    .foregroundStyle(PnColor.inkDefault)
                    .monospacedDigit()
                Text("kcal")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(PnColor.inkDefault)
                if let waiting = waitingLine {
                    Text(waiting)
                        .font(.subheadline)
                        .foregroundStyle(PnColor.inkSoft)
                }
            }
            // Typed calorie figures and foods still "en calcul…": no macros known, never "P 0 g" (website#207).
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
        if computing > 0 { return Strings.active.slotTrayComputing(computing + toCompute) }
        if toCompute > 0 { return Strings.active.slotTrayToCompute(toCompute) }
        return nil
    }

    // MARK: - Pulled up

    var expandedSlotTray: some View {
        let t = Strings.active
        return GeometryReader { geometry in
            ZStack(alignment: .bottom) {
                PnRole.dialogScrim
                    .ignoresSafeArea()
                    .onTapGesture { tray.collapse() }
                    .accessibilityHidden(true)
                VStack(spacing: 0) {
                    handle.padding(.top, 8)
                    HStack(alignment: .firstTextBaseline) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(t.trayTitle(slot))
                                .font(.system(.title, design: .serif))
                                .foregroundStyle(PnColor.inkDefault)
                                .accessibilityAddTraits(.isHeader)
                            Text(t.addTrayFoods(slotFoods.count))
                                .font(.subheadline)
                                .foregroundStyle(PnColor.inkSoft)
                        }
                        Spacer()
                        Button(t.addTrayCollapse) { tray.collapse() }
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(PnColor.brandLeafDeep)
                            .accessibilityIdentifier("tray-collapse")
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 10)
                    .contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance: 12).onEnded { value in
                        if value.translation.height > 40 { tray.collapse() }
                    })
                    ScrollView {
                        SlotFoodList(
                            foods: slotFoods,
                            openFood: { openFood = TrayFood(id: $0.id) },
                            deleteFood: { food in Task { await editor.delete(food.id) } })
                            .padding(16)
                    }
                    .accessibilityIdentifier("tray-rows")
                    if let offer = editor.offer {
                        UndoSnackbar(offer: offer) { editor.undo() }.id(offer.id)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(t.addMealTotal).font(.subheadline).foregroundStyle(PnColor.inkSoft)
                        slotFigure
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .combine)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(PnColor.surfaceCard.ignoresSafeArea(edges: .bottom))
                }
                .frame(maxWidth: .infinity)
                .frame(height: geometry.size.height * 0.86)
                .background(
                    UnevenRoundedRectangle(topLeadingRadius: 24, topTrailingRadius: 24, style: .continuous)
                        .fill(PnColor.surfacePaper)
                        .ignoresSafeArea(edges: .bottom))
            }
        }
    }
}
