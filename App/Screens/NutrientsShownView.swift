// SPDX-License-Identifier: MPL-2.0

import PocketNutritionCore
import PocketNutritionStrings
import SwiftUI

/// Réglages → Nutriments affichés (meal-logging topic 1b, decision 11): tick and reorder the nutrients the day
/// card shows. The ticked rows have drag handles; a band after the sixth says the rest go to Détail du jour;
/// "Par défaut" goes back to the three macros. The unticked nutrients follow, in the catalogue's order.
///
/// With daily targets on, the list is the targets' watch list (the Objectifs screen edits the same list).
/// VoiceOver reorders with the row's "Monter" / "Descendre" actions.
struct NutrientsShownView: View {
    @Environment(\.pnTheme) private var theme
    @Environment(TargetsStore.self) private var targets
    @Environment(NutrientsShownStore.self) private var store
    @AppStorage(TargetsFeature.defaultsKey) private var isTargetsEnabled = TargetsFeature.defaultEnabled

    /// A ticked nutrient, or the band drawn after the sixth.
    private enum Row: Hashable {
        case nutrient(String)
        case band
    }

    var body: some View {
        let s = Strings.active
        let state = store.state(targets: targets, isTargetsEnabled: isTargetsEnabled)
        let rows = Self.rows(state.chosen)
        List {
            Section {
                Text(s.nutrientsShownSubtitle)
                    .font(.subheadline)
                    .foregroundStyle(theme.foregroundSoft)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 0, leading: 4, bottom: 0, trailing: 4))
            }
            Section(s.nutrientsShownSectionChosen(state.chosen.count)) {
                ForEach(rows, id: \.self) { row in
                    switch row {
                    case .band:
                        band(s)
                    case .nutrient(let key):
                        chosenRow(key, state: state, s: s)
                    }
                }
                .onMove { source, destination in
                    let moved = moving(rows, fromOffsets: source, toOffset: destination).compactMap { row -> String? in
                        if case .nutrient(let key) = row { return key }
                        return nil
                    }
                    store.apply(state.choosing(moved), targets: targets)
                }
            }
            if !state.others.isEmpty {
                Section(s.nutrientsShownOthers) {
                    ForEach(state.others, id: \.self) { key in
                        otherRow(key, state: state, s: s)
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .pnListHeaderBand(overlapsCard: false)
        .pnScreen()
        .pnBackControl()
        // Always editing, so the ticked rows show their drag handles; no row can be deleted.
        .environment(\.editMode, .constant(.active))
        .navigationTitle(s.nutrientsShownTitle)
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            PnBarControls {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(s.nutrientsShownReset) { store.apply(state.resetting(), targets: targets) }
                        .disabled(state.isDefault)
                        .accessibilityIdentifier("nutrients-shown-reset")
                        .pnBarControl()
                }
            }
        }
    }

    /// The ticked nutrients, with the band after the sixth when there are more than six.
    private static func rows(_ chosen: [String]) -> [Row] {
        var rows = chosen.map(Row.nutrient)
        if chosen.count > maxCardLines { rows.insert(.band, at: maxCardLines) }
        return rows
    }

    private func chosenRow(_ key: String, state: NutrientsShown, s: AppTexts) -> some View {
        let index = state.chosen.firstIndex(of: key) ?? 0
        return Button {
            store.apply(state.toggling(key), targets: targets)
        } label: {
            label(key, isTicked: true, s: s)
        }
        .buttonStyle(.plain)
        .listRowBackground(theme.cardBackground)
        .accessibilityAddTraits(.isSelected)
        .accessibilityIdentifier("nutrients-shown-\(key)")
        .accessibilityActions {
            if index > 0 {
                Button(s.nutrientsShownMoveUp) { store.apply(state.moving(key, by: -1), targets: targets) }
            }
            if index < state.chosen.count - 1 {
                Button(s.nutrientsShownMoveDown) { store.apply(state.moving(key, by: 1), targets: targets) }
            }
        }
    }

    private func otherRow(_ key: String, state: NutrientsShown, s: AppTexts) -> some View {
        Button {
            store.apply(state.toggling(key), targets: targets)
        } label: {
            label(key, isTicked: false, s: s)
        }
        .buttonStyle(.plain)
        .listRowBackground(theme.cardBackground)
        .accessibilityIdentifier("nutrients-shown-\(key)")
    }

    /// The check circle, the name and the unit, as the mockup draws them.
    private func label(_ key: String, isTicked: Bool, s: AppTexts) -> some View {
        HStack(spacing: 14) {
            Image(systemName: isTicked ? "checkmark.circle.fill" : "circle")
                .font(.title2)
                .foregroundStyle(isTicked ? theme.tint : theme.foregroundSoft)
                .accessibilityHidden(true)
            Text(NutrientDisplay.shortName(key, s))
                .font(.body)
                .foregroundStyle(theme.foreground)
            Spacer(minLength: 8)
            Text(NutrientDisplay.lineUnit(key))
                .font(.subheadline)
                .foregroundStyle(theme.foregroundSoft)
                .accessibilityHidden(true)
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }

    private func band(_ s: AppTexts) -> some View {
        Text(s.nutrientsShownCapBand)
            .font(.footnote)
            .foregroundStyle(theme.foregroundSoft)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, 38)
            .listRowBackground(theme.surfaceSoft)
            .moveDisabled(true)
            .accessibilityIdentifier("nutrients-shown-band")
    }
}
