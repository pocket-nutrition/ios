// SPDX-License-Identifier: MPL-2.0

import SwiftUI
import PocketNutritionCore

/// One food of "À vérifier": what was said, then the proposed food on the add screen's own row, whose "+" adds it
/// as shown. Open, it has the cooking pill and the portion ladder of a food, the other foods proposed, the search
/// for another one, and "Ignorer".
///
/// A food with nothing to add yet (none proposed, unknown to the catalogue, no answer) shows why, with the ways out.
struct ReviewFoodRow: View {

    struct Actions {
        let toggle: () -> Void
        let edit: (MealIngredient) -> Void
        let choose: (Int) -> Void
        let retry: () -> Void
        let searchOther: () -> Void
        let ignore: () -> Void
        let add: () -> Void
    }

    @Environment(\.pnTheme) private var theme
    let food: CaptureReview.Food
    let isOpen: Bool
    var isWeightFocused: FocusState<Bool>.Binding
    let actions: Actions

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(Strings.active.reviewHeard(food.item.rawText))
                .font(.caption)
                .foregroundStyle(theme.foregroundSoft)
                .padding(.horizontal, 14)
                .padding(.top, 10)
            switch food.state {
            case .looking:
                HStack(spacing: 10) {
                    ProgressView().controlSize(.small)
                    Text(Strings.active.voiceImporting).font(.subheadline).foregroundStyle(theme.foregroundSoft)
                }
                .padding(.horizontal, 14)
                .frame(minHeight: AddRow.height)
            case .found(let suggestion):
                found(suggestion)
            case .noCandidate:
                problem(Strings.active.voiceNoCandidates)
            case .notInCatalogue:
                problem(Strings.active.voiceReasonUnknown)
            case .lookupFailed:
                problem(Strings.active.voiceReasonLookupFailed, canRetry: true)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("review-food-\(food.item.rawText)")
    }

    // MARK: - Found

    @ViewBuilder
    private func found(_ suggestion: IngredientSuggestion) -> some View {
        AddRow(
            thumbnail: .suggestion(suggestion),
            title: suggestion.isRecipe ? Strings.active.searchRecipePrefix(suggestion.label) : suggestion.label,
            detail: detail(suggestion), badge: suggestion.isProduct ? .product : nil, isAdded: false,
            onTapRow: actions.toggle, onAdd: actions.add)
            .accessibilityAction(named: Text(Strings.active.slotFoodsEditA11y), actions.toggle)
        if isOpen {
            VStack(alignment: .leading, spacing: 12) {
                if let row = food.row {
                    let binding = Binding(get: { food.row ?? row }, set: { actions.edit($0) })
                    CookingMethodPill(row: binding)
                    PortionLadder(row: binding, isValueFieldFocused: isWeightFocused) {
                        isWeightFocused.wrappedValue = false
                    }
                }
                choices
                Button(Strings.active.voiceAddToMeal, action: actions.add)
                    .buttonStyle(PrimaryButtonStyle())
                    .accessibilityIdentifier("review-add")
                waysOut
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 8)
        }
    }

    /// "140 g · portion habituelle · Bonduelle", or a recipe's components.
    private func detail(_ suggestion: IngredientSuggestion) -> String {
        guard let row = food.row else {
            return (suggestion.recipeComponents ?? []).map(\.ingredient.label).joined(separator: ", ")
        }
        let quantity = Strings.active.journalFoodDetail(
            quantity: roundHalfUp(row.quantity), unit: row.unit, method: row.cookingMethod)
        return [quantity, food.isUsualPortion ? Strings.active.reviewUsualPortion : nil, suggestion.brand]
            .compactMap { $0 }.joined(separator: " · ")
    }

    // MARK: - Choices

    /// The other foods proposed for the same words, told apart by their brand.
    @ViewBuilder
    private var choices: some View {
        let others = Array(food.item.candidates.enumerated()).filter { $0.offset != food.choice }
        if !others.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                Text(Strings.active.reviewOtherChoices)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(theme.foregroundSoft)
                    .accessibilityAddTraits(.isHeader)
                ForEach(others, id: \.offset) { position, candidate in
                    Button { actions.choose(position) } label: {
                        HStack(spacing: 8) {
                            Text(candidate.name ?? candidate.ingredientId)
                                .font(.subheadline)
                                .foregroundStyle(theme.foreground)
                            if let origin = origin(of: candidate) {
                                Text(origin).font(.caption).foregroundStyle(theme.foregroundSoft)
                            }
                            Spacer(minLength: 0)
                        }
                        .lineLimit(1)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    /// The brand of a packaged product, or that it is one.
    private func origin(of candidate: RecognitionCandidate) -> String? {
        candidate.isProduct ? candidate.brand ?? Strings.active.searchProductBadge : nil
    }

    // MARK: - Nothing to add yet

    private func problem(_ text: String, canRetry: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(text).font(.subheadline).foregroundStyle(theme.foreground)
            if canRetry {
                Button(Strings.active.voiceRetryLookup, action: actions.retry)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(theme.tint)
                    .frame(minHeight: 44)
            }
            choices
            waysOut
        }
        .padding(.horizontal, 14)
        .padding(.top, 6)
        .padding(.bottom, 8)
    }

    private var waysOut: some View {
        HStack {
            Button(Strings.active.reviewSearchOther, action: actions.searchOther)
                .foregroundStyle(theme.tint)
                .accessibilityIdentifier("review-search-other")
            Spacer(minLength: 8)
            Button(Strings.active.reviewIgnore, action: actions.ignore)
                .foregroundStyle(theme.foregroundSoft)
                .accessibilityIdentifier("review-ignore")
        }
        .font(.subheadline.weight(.semibold))
        .buttonStyle(.plain)
        .frame(minHeight: 44)
    }
}
