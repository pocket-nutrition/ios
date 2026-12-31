// SPDX-License-Identifier: MPL-2.0

import SwiftUI
import PocketNutritionCore

/// Names a meal and saves it as a dish. The name is suggested from the main ingredients; "makes N
/// portions" is what lets a batch (a gratin for 4) be applied a quarter at a time later.
struct SaveDishSheet: View {
    @Environment(\.pnTheme) private var theme
    let items: [MealItem]
    let onSave: (_ name: String, _ servings: Int) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var servings = 1

    init(items: [MealItem], onSave: @escaping (String, Int) -> Void) {
        self.items = items
        self.onSave = onSave
        _name = State(initialValue: items.filter { !$0.isQuickAdd }.prefix(3).map(\.label).joined(separator: ", "))
    }

    var body: some View {
        let t = Strings.active
        NavigationStack {
            Form {
                TextField(t.dishNameField, text: $name)
                    .textInputAutocapitalization(.sentences)
                    .accessibilityIdentifier("dish-name-field")
                Stepper(t.dishServings(servings), value: $servings, in: 1...12)
                Section {
                    Text(items.filter { !$0.isQuickAdd }.map(\.label).joined(separator: " · "))
                        .font(.footnote)
                        .foregroundStyle(theme.foregroundSoft)
                }
            }
            .navigationTitle(t.slotMenuSaveAsDish)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                // On two lines if need be: on one, "Enregistrer comme plat" was cut to "Enregistrer…" between
                // the two buttons of a 375 pt wide phone.
                ToolbarItem(placement: .principal) {
                    Text(t.slotMenuSaveAsDish)
                        .font(.headline)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .accessibilityAddTraits(.isHeader)
                }
                ToolbarItem(placement: .cancellationAction) { Button(t.searchCancel) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(t.dishSave) {
                        onSave(name, servings)
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        .presentationDetents([.medium])
    }
}

/// The head of a dish applied to the meal: its name, energy, and a portion stepper that rescales every
/// ingredient of the dish at once. Tapping it shows or hides the ingredients, which stay editable.
struct DishGroupHeader: View {
    @Environment(\.pnTheme) private var theme
    let name: String
    let summary: String
    let kcal: NutrientSum?
    let servings: Int
    let parts: Double
    let isExpanded: Bool
    let onToggle: () -> Void
    let onParts: (Double) -> Void

    static let steps: [Double] = [0.5, 1, 1.5, 2]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button(action: onToggle) {
                HStack {
                    Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(theme.foregroundSoft)
                    Text(name).font(.subheadline.weight(.semibold)).foregroundStyle(theme.foreground)
                    Spacer()
                    if let kcal { Text(figures: formatKcal(kcal.rounded, lang: LanguageSettings.shared.effective, minimum: kcal.minimum)).font(.subheadline).foregroundStyle(theme.tint) }
                }
            }
            .buttonStyle(.borderless)
            HStack(spacing: 6) {
                ForEach(Self.steps, id: \.self) { step in
                    Button {
                        onParts(step)
                    } label: {
                        Text(Self.label(step))
                            .font(.footnote.weight(step == parts ? .semibold : .regular))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(step == parts ? PnColor.brandLeaf.opacity(0.18) : theme.screenGround)
                            .clipShape(Capsule())
                            .foregroundStyle(step == parts ? theme.tint : theme.foreground)
                    }
                    .buttonStyle(.borderless)
                }
                Text(Strings.active.dishPartsUnit(servings: servings))
                    .font(.caption)
                    .foregroundStyle(theme.foregroundSoft)
            }
            if !isExpanded {
                Text(figures: summary).font(.caption).foregroundStyle(theme.foregroundSoft).lineLimit(2)
            }
        }
        .padding(.vertical, 4)
    }

    static func label(_ step: Double) -> String {
        switch step {
        case 0.5: "½"
        case 1.5: "1½"
        default: String(Int(step))
        }
    }
}
