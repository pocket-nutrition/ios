// SPDX-License-Identifier: MPL-2.0

import SwiftUI
import PocketNutritionCore

/// One line of an empty slot's offer on Aujourd'hui: its title ("Comme hier midi"),
/// yesterday's foods of its source slot with their kcal, and the copy a tap makes.
struct YesterdayOfferLine: Identifiable {
    let source: MealSlot
    let title: String
    /// "Flocons d'avoine · Banane · 289 kcal".
    let summary: String
    let copy: () -> Void

    var id: MealSlot { source }
}

/// An empty slot: "Pas encore noté", then on Aujourd'hui one line per slot of yesterday it offers to copy
/// (`sameAsYesterday`): yesterday's lunch and dinner for Déjeuner and Dîner, yesterday's same slot otherwise.
struct SlotEmptyCard: View {
    @Environment(\.pnTheme) private var theme
    let slot: MealSlot
    let offers: [YesterdayOfferLine]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(Strings.active.todayNotLoggedYet)
                .font(.subheadline)
                .foregroundStyle(theme.foregroundSoft)
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
            ForEach(offers) { offer in
                Divider().overlay(theme.hairline).padding(.leading, 14)
                line(offer)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .pnCard()
    }

    private func line(_ offer: YesterdayOfferLine) -> some View {
        Button(action: offer.copy) {
            HStack(alignment: .center, spacing: 10) {
                Image(systemName: "clock.arrow.circlepath")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(theme.tint)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(offer.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(theme.tint)
                    Text(figures: offer.summary)
                        .font(.caption)
                        .foregroundStyle(theme.foregroundSoft)
                        .lineLimit(2)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("same-as-yesterday-\(slot.rawValue)-\(offer.source.rawValue)")
    }
}
