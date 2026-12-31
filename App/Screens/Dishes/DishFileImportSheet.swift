// SPDX-License-Identifier: MPL-2.0

import SwiftUI
import PocketNutritionCore

/// "Importer des plats" (meal-logging topic 6, step 7): the file's name and counts, one ticked row per dish,
/// a dish already on the phone unticked and tagged "Déjà dans vos plats", the line saying kcal are
/// recalculated, then "Importer N plats" and "Annuler". The file's favourite foods are always merged; they
/// are counted in the subtitle and have no row.
struct DishFileImportSheet: View {
    @Environment(\.pnTheme) private var theme
    @Environment(\.pnGround) private var ground
    let preview: DishFilePreview
    /// The ticked dishes and every favourite of the file.
    let onImport: ([ImportedDish], [ImportedFavourite]) -> Void
    let onCancel: () -> Void

    @State private var ticked: Set<Int>

    init(
        preview: DishFilePreview, onImport: @escaping ([ImportedDish], [ImportedFavourite]) -> Void,
        onCancel: @escaping () -> Void
    ) {
        self.preview = preview
        self.onImport = onImport
        self.onCancel = onCancel
        let dishes = preview.content.dishes
        _ticked = State(initialValue: Set(dishes.indices.filter { !dishes[$0].alreadyHere }))
    }

    private var newFavourites: Int {
        preview.content.favourites.filter { $0.key != nil && !$0.alreadyHere }.count
    }

    var body: some View {
        let t = Strings.active
        let dishes = preview.content.dishes
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(t.dishFileImport)
                    .font(.title2)
                    .fontDesign(.serif)
                    .foregroundStyle(theme.foreground)
                    .accessibilityAddTraits(.isHeader)
                Text(subtitle)
                    .font(.footnote)
                    .foregroundStyle(theme.foregroundSoft)
                    .accessibilityIdentifier("dish-import-summary")
            }
            .padding(.top, 20)

            if !dishes.isEmpty {
                // The card at its own height when it fits, scrolling only for a long file.
                ViewThatFits(in: .vertical) {
                    dishCard(dishes)
                    ScrollView { dishCard(dishes) }
                }
            }

            Text(t.dishFileRecalculated)
                .font(.footnote)
                .foregroundStyle(theme.foregroundSoft)
                .padding(.horizontal, 4)

            Button(t.dishFileImportAction(ticked.count)) {
                onImport(ticked.sorted().map { dishes[$0] }, preview.content.favourites)
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(ticked.isEmpty && newFavourites == 0)
            .accessibilityIdentifier("dish-import-confirm")
            .padding(.top, 4)

            Button(t.dishFileCancel, action: onCancel)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(theme.accent)
                .frame(maxWidth: .infinity, minHeight: 44)
                .accessibilityIdentifier("dish-import-cancel")
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(ground)
    }

    private func dishCard(_ dishes: [ImportedDish]) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(dishes.enumerated()), id: \.offset) { index, dish in
                if index > 0 { Divider().overlay(theme.hairline).padding(.leading, 52) }
                row(dish, index: index)
            }
        }
        .pnCard()
    }

    /// "Mes plats 2026-12-02.pndishes · 3 plats, 4 favoris": a count that is 0 is left out.
    private var subtitle: String {
        let t = Strings.active
        var counts: [String] = []
        if !preview.content.dishes.isEmpty { counts.append(t.dishFileSummaryDishes(preview.content.dishes.count)) }
        if !preview.content.favourites.isEmpty {
            counts.append(t.dishFileSummaryFavourites(preview.content.favourites.count))
        }
        return "\(preview.fileName) · \(counts.joined(separator: ", "))"
    }

    private func row(_ dish: ImportedDish, index: Int) -> some View {
        let t = Strings.active
        let isTicked = ticked.contains(index)
        return Button {
            if isTicked { ticked.remove(index) } else { ticked.insert(index) }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: isTicked ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isTicked ? theme.tint : theme.foregroundSoft)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(dish.name)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(theme.foreground)
                        .lineLimit(2)
                    Text(t.dishesIngredients(dish.ingredients.count))
                        .font(.caption)
                        .foregroundStyle(theme.foregroundSoft)
                }
                Spacer(minLength: 8)
                if dish.alreadyHere {
                    Text(t.dishFileAlreadyHere)
                        .font(.caption2.weight(.medium))
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(theme.surfaceSoft)
                        .foregroundStyle(theme.foregroundSoft)
                        .clipShape(Capsule())
                }
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 60)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isTicked ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("dish-import-row")
    }
}

/// The system share sheet for the exported file: Save to Files, AirDrop, Mail, Drive…
struct DishFileShareSheet: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [url], applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
