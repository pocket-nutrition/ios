// SPDX-License-Identifier: MPL-2.0

import SwiftUI
import PocketNutritionCore

/// Dish mode's draft, in a tray at the bottom of the add screen (meal-logging step 6): a dish is saved only
/// once named, so its foods wait here (a slot's foods are saved at once and shown by `+SlotTray` instead).
///
/// Collapsed: "Nouveau plat · 2 aliments ⌃", the live kcal and P/G/L, and "Enregistrer le plat". Pulled up (a
/// tap on the summary, or dragging the handle up): the dish's rows with their kcal, one open at a time with its
/// cooking pill, portion ladder and "OK", the applied dishes with their ½ · 1 · 1½ · 2, then the total and
/// "Enregistrer le plat". Swipe a row to remove it.
extension MealBuilderView {

    // MARK: - Collapsed

    var collapsedTray: some View {
        let t = Strings.active
        return VStack(spacing: 10) {
            handle
            errorRow
            // The summary line has the tray's whole width, above the figure and the button: beside "Enregistrer le
            // plat" on a 375 pt phone, "Nouveau plat · 1 aliment" broke over two lines.
            VStack(alignment: .leading, spacing: 4) {
                Button(action: expandTray) {
                    HStack(spacing: 6) {
                        // A long dish name gives way before the count does.
                        Group {
                            Text(dishTitle).lineLimit(1)
                            Text("· " + t.addScreenTrayFoods(items.count)).fixedSize()
                        }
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
                .accessibilityHint(t.addScreenTrayExpandA11y)
                .accessibilityIdentifier("tray-summary")
                HStack(alignment: .center, spacing: 12) {
                    Button(action: expandTray) {
                        totalFigure
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .combine)
                    .accessibilityHint(t.addScreenTrayExpandA11y)
                    saveButton
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 10)
        .background(
            UnevenRoundedRectangle(topLeadingRadius: 22, topTrailingRadius: 22, style: .continuous)
                .fill(PnColor.surfaceCard)
                .shadow(color: .black.opacity(0.08), radius: 12, y: -2)
                .ignoresSafeArea(edges: .bottom))
        .gesture(DragGesture(minimumDistance: 12).onEnded { value in
            if value.translation.height < -24 { tray.expand(rowCount: items.count) }
        })
    }

    func expandTray() {
        isQueryFocused = false
        tray.expand(rowCount: trayRowCount)
    }

    /// The drag handle, a short capsule; VoiceOver uses the summary and "Réduire" instead.
    var handle: some View {
        Capsule().fill(PnColor.inkLine).frame(width: 36, height: 5).accessibilityHidden(true)
    }

    /// "583 kcal" in the serif, then "P 37 g · G 78 g · L 14 g"; a spinner while the total is refreshed.
    private var totalFigure: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                if hasNoCountableResult {
                    Text(Strings.active.resultsTotalUnknown)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(PnColor.inkSoft)
                } else if results == nil {
                    ProgressView().controlSize(.small)
                } else {
                    Text(figures: formatWhole(
                        totals.energyKcal.rounded, lang: LanguageSettings.shared.effective,
                        minimum: totals.energyKcal.minimum))
                        .font(.system(.title, design: .serif))
                        .foregroundStyle(PnColor.inkDefault)
                        .monospacedDigit()
                    Text("kcal")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(PnColor.inkDefault)
                    if isComputingTotals { ProgressView().controlSize(.mini) }
                }
            }
            // A meal of quick adds only has typed energy and unknown macros, not zero grams.
            if results != nil && !hasNoCountableResult && items.contains(where: { !$0.isQuickAddRow }) {
                Text(figures: macroSummary).font(.caption).foregroundStyle(PnColor.inkSoft)
            }
        }
    }

    private var saveButton: some View {
        Button(Strings.active.addScreenSaveDish) { saveDish() }
            .buttonStyle(PrimaryButtonStyle())
            .frame(maxWidth: 200)
            // Nothing to save before the first total lands, and nothing to save twice.
            .disabled(results == nil || hasSaved)
            .accessibilityIdentifier("tray-save")
    }

    @ViewBuilder
    private var errorRow: some View {
        if let errorMessage {
            HStack {
                Text(Strings.active.errorsPrefix(errorMessage))
                    .font(.footnote)
                    .foregroundStyle(PnColor.onSoftBad)
                Spacer()
                Button(Strings.active.errorsRetry) { scheduleRecompute(debounced: false) }
                    .font(.footnote.weight(.semibold))
            }
            .padding(12)
            .background(PnColor.statusBadSoft)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    // MARK: - Pulled up

    var expandedTray: some View {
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
                            Text(dishTitle)
                                .font(.system(.title, design: .serif))
                                .foregroundStyle(PnColor.inkDefault)
                                .accessibilityAddTraits(.isHeader)
                            Text(t.addScreenTrayFoods(items.count))
                                .font(.subheadline)
                                .foregroundStyle(PnColor.inkSoft)
                        }
                        Spacer()
                        Button(t.addScreenTrayCollapse) { tray.collapse() }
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
                    trayRows
                    if !isEditingWeight {
                        VStack(spacing: 10) {
                            errorRow
                            HStack(alignment: .center, spacing: 12) {
                                // A dish is not a meal: its figure stands alone.
                                totalFigure
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .accessibilityElement(children: .combine)
                                saveButton
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                        .background(PnColor.surfaceCard.ignoresSafeArea(edges: .bottom))
                    }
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

    /// The dish's rows: each applied dish's head just before its rows, a folded dish hiding them. A List, for the
    /// swipe that removes a row.
    private var trayRows: some View {
        List {
            ForEach(listEntries) { entry in
                switch entry {
                case .group(let group):
                    DishGroupHeader(
                        name: group.name,
                        summary: groupMembers(group).map(\.label).joined(separator: " · "),
                        kcal: groupKcal(group),
                        servings: group.servings,
                        parts: group.parts,
                        isExpanded: expandedGroups.contains(group.id),
                        onToggle: {
                            if expandedGroups.contains(group.id) { expandedGroups.remove(group.id) } else { expandedGroups.insert(group.id) }
                        },
                        onParts: { setParts($0, for: group.id) }
                    )
                    .listRowBackground(PnColor.surfaceCard)
                case .row(let id):
                    if let index = items.firstIndex(where: { $0.id == id }) {
                        rowView(index)
                    }
                }
            }
            .onDelete { offsets in
                offsets.map { listEntries[$0] }.forEach(deleteEntry)
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .accessibilityIdentifier("tray-rows")
    }

    /// A dish's row, bound by id rather than by index: the list can redraw while a row is being removed. A
    /// dish holds foods only, never a typed energy figure.
    private func rowView(_ index: Int) -> some View {
        let snapshot = items[index]
        return MealIngredientRow(
            row: Binding(
                get: { items.first { $0.id == snapshot.id } ?? snapshot },
                set: { new in
                    if let current = items.firstIndex(where: { $0.id == snapshot.id }) { items[current] = new }
                }),
            isUnavailable: unavailableRowIds.contains(snapshot.id),
            isIncomplete: isRowIncomplete(snapshot.id),
            kcal: rowKcal(snapshot.id),
            isExpanded: tray.openRow == snapshot.id,
            onToggleExpand: {
                isQueryFocused = false
                tray.tapRow(snapshot.id)
            },
            onConfirm: { tray.confirmRow() },
            onEditingWeightChange: { isEditingWeight = $0 }
        )
        .listRowBackground(tray.openRow == snapshot.id ? PnColor.surfaceCream : PnColor.surfaceCard)
    }
}
