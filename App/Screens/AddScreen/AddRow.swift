// SPDX-License-Identifier: MPL-2.0

import SwiftUI
import PocketNutritionCore

/// One row of the add screen's lists (meal-logging topic 3): a thumbnail, a name and a detail line, then a
/// ★ favourite toggle and a one-tap "+" that turns into a tick once the food is in the meal. The same row
/// lists recents, favourites, dishes and catalogue results, so adding works the same everywhere.
///
/// The "+" and the ★ are the row's two buttons. A tap elsewhere on the row adds too, as tapping a result
/// always did; once the row is ticked, a tap on it or on its tick opens the food (`onOpen`).
/// VoiceOver reads the row as its name and detail, then the two buttons.
struct AddRow: View {
    @Environment(\.pnTheme) private var theme

    enum Thumbnail {
        /// A catalogue result: its Open Food Facts photo, its food-group glyph, or the recipe glyph.
        case suggestion(IngredientSuggestion)
        /// A food from the phone (recent, favourite): its first letter on cream.
        case letter(String)
        /// A saved dish.
        case dish
        /// A quick add: an SF Symbol on cream.
        case symbol(String)
    }

    /// Fixed row height: a 44-point thumbnail plus 10 points above and below.
    static let height: CGFloat = 64

    let thumbnail: Thumbnail
    let title: String
    let detail: String?
    var badge: Badge?
    /// Nil when the row has no star (a quick add).
    var isStarred: Bool?
    let isAdded: Bool
    var onStar: () -> Void = {}
    /// A dish row's kcal per portion ("357 kcal / la portion", "—" until known); nil on any other row.
    var dishKcal: DishKcalFigure?
    /// What VoiceOver reads for the "+" when the title already says "Ajouter" (the quick add); nil reads
    /// "Ajouter {title}".
    var addA11yLabel: String?
    /// What a tap on the ticked row does: the food's sheet. Nil where an added row has nothing to open (a
    /// recipe, a dish): the tick then stays inert.
    var onOpen: (() -> Void)?
    /// What a tap on the row beside its "+" does, when that is not adding: a food of "À vérifier" opens to be
    /// checked.
    var onTapRow: (() -> Void)?
    let onAdd: () -> Void

    enum Badge { case product, recipe(Int) }

    var body: some View {
        let t = Strings.active
        HStack(spacing: 12) {
            HStack(spacing: 12) {
                thumbnailView
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(theme.foreground)
                        .lineLimit(1)
                    HStack(spacing: 6) {
                        if let detail {
                            Text(detail).font(.caption).foregroundStyle(theme.foregroundSoft).lineLimit(1)
                        }
                        badgeView
                    }
                }
                Spacer(minLength: 4)
                if let dishKcal { dishKcal }
            }
            .contentShape(Rectangle())
            .onTapGesture { if let onTapRow { onTapRow() } else { tap() } }
            .accessibilityElement(children: .combine)

            if let isStarred {
                Button(action: onStar) {
                    Image(systemName: isStarred ? "star.fill" : "star")
                        .font(.body)
                        .foregroundStyle(isStarred ? PnColor.brandCarrot : theme.foregroundSoft)
                        .frame(width: 36, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isStarred ? t.addScreenFavouriteRemove : t.addScreenFavouriteAdd)
                .accessibilityValue(title)
            }
            Button(action: tap) {
                ZStack {
                    Circle().fill(isAdded ? theme.okSoft : theme.actionBackground)
                    Image(systemName: isAdded ? "checkmark" : "plus")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(isAdded ? theme.onOkSoft : theme.actionForeground)
                }
                .frame(width: 32, height: 32)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(isAdded && onOpen == nil)
            .accessibilityLabel(isAdded ? t.addScreenAddedA11y(title) : addA11yLabel ?? t.addScreenAddA11y(title))
            .accessibilityHint(isAdded && onOpen != nil ? t.slotFoodsEditA11y : "")
        }
        .padding(.leading, 14)
        .padding(.trailing, 8)
        .frame(minHeight: Self.height)
    }

    /// Adds, or opens what was added.
    private func tap() {
        if !isAdded {
            onAdd()
        } else {
            onOpen?()
        }
    }

    @ViewBuilder
    private var thumbnailView: some View {
        switch thumbnail {
        case .suggestion(let suggestion):
            SuggestionThumbnail(suggestion: suggestion)
        case .letter(let label):
            Text(label.first.map { String($0).uppercased() } ?? "·")
                .font(.system(.title3, design: .serif))
                .foregroundStyle(theme.tint)
                .frame(width: 44, height: 44)
                .background(theme.surfaceSoft, in: RoundedRectangle(cornerRadius: 8))
                .accessibilityHidden(true)
        case .symbol(let name):
            Image(systemName: name)
                .font(.body)
                .foregroundStyle(theme.foregroundSoft)
                .frame(width: 44, height: 44)
                .background(theme.surfaceSoft, in: RoundedRectangle(cornerRadius: 8))
                .accessibilityHidden(true)
        case .dish:
            Image(systemName: "fork.knife")
                .font(.body)
                .foregroundStyle(theme.onPlumSoft)
                .frame(width: 44, height: 44)
                .background(theme.plumSoft, in: RoundedRectangle(cornerRadius: 8))
                .accessibilityHidden(true)
        }
    }

    @ViewBuilder
    private var badgeView: some View {
        switch badge {
        case .product:
            Text(Strings.active.searchProductBadge)
                .font(.caption2.weight(.medium))
                .padding(.horizontal, 6).padding(.vertical, 2)
                .background(theme.seaSoft)
                .foregroundStyle(theme.onSeaSoft)
                .clipShape(Capsule())
        case .recipe(let count):
            Text(Strings.active.searchRecipeComponentCount(count))
                .font(.caption2.weight(.medium))
                .padding(.horizontal, 6).padding(.vertical, 2)
                .background(theme.plumSoft)
                .foregroundStyle(theme.onPlumSoft)
                .clipShape(Capsule())
        case nil:
            EmptyView()
        }
    }
}

extension AddRow {
    /// A catalogue result. A recipe reads "Recette : …" and lists its components; anything else shows its
    /// brand and reference weight.
    /// `showsProductBadge` is false under Tout's "Vendu en magasin" header, which already says it.
    init(
        suggestion: IngredientSuggestion, isStarred: Bool?, isAdded: Bool, showsProductBadge: Bool = true,
        onStar: @escaping () -> Void, onOpen: (() -> Void)?, onAdd: @escaping () -> Void
    ) {
        let lang = LanguageSettings.shared.effective
        let title = suggestion.isRecipe
            ? Strings.active.searchRecipePrefix(suggestion.label)
            : suggestion.label
        let detail: String?
        if suggestion.isRecipe {
            let names = (suggestion.recipeComponents ?? []).map(\.ingredient.label)
            detail = names.isEmpty ? nil : names.joined(separator: ", ")
        } else {
            // The amount "+" adds: the API's servingG, "1 Part", in millilitres for a food shown in them.
            let unit = suggestion.displayUnit == "ml" ? "mL" : "g"
            let grams = suggestion.servingG.map { "\(formatNumber($0, lang: lang)) \(unit)" }
            let joined = [suggestion.brand, grams].compactMap { $0 }.joined(separator: " · ")
            detail = joined.isEmpty ? nil : joined
        }
        let badge: Badge? = suggestion.isRecipe
            ? .recipe((suggestion.recipeComponents ?? []).count)
            : (suggestion.isProduct && showsProductBadge ? .product : nil)
        self.init(
            thumbnail: .suggestion(suggestion), title: title, detail: detail, badge: badge, isStarred: isStarred,
            isAdded: isAdded, onStar: onStar, onOpen: onOpen, onAdd: onAdd)
    }
}

/// A fixed 44-point square whatever it contains, so the labels stay aligned down the list: an Open Food
/// Facts photo when there is one, else the food-group glyph, so a curated ingredient never shows a hole
/// where a product shows a photo.
struct SuggestionThumbnail: View {
    @Environment(\.pnTheme) private var theme
    let suggestion: IngredientSuggestion

    var body: some View {
        ZStack {
            // Cream, the recessed surface: the row sits on a white card, where a white slot would vanish.
            RoundedRectangle(cornerRadius: 8).fill(suggestion.isProduct ? theme.seaSoft : theme.surfaceSoft)
            if suggestion.isRecipe {
                Text("🍲").font(.title3)
            } else if let raw = suggestion.imageUrl, let url = URL(string: raw) {
                // AsyncImage rather than a dependency: SwiftUI's own, cached within the session, and only
                // fetched for rows on screen. A dead link falls back to the glyph.
                AsyncImage(url: url) { phase in
                    if case .success(let image) = phase {
                        image.resizable().aspectRatio(contentMode: .fill)
                    } else {
                        glyph
                    }
                }
            } else {
                glyph
            }
        }
        .frame(width: 44, height: 44)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .accessibilityHidden(true)
    }

    /// The food-group icon, or a neutral mark when the group has none (`sauce`, `seaweed` and `other` are
    /// unmapped on purpose, and `other` is what every product and recipe carries).
    private var glyph: some View {
        Text(foodGroupIcon(suggestion.foodGroup) ?? "🍽️")
            .font(.title3)
            .foregroundStyle(theme.foregroundSoft)
    }
}

/// A section of the add screen: an upper-case caption, then its rows on one white card.
struct AddSection<Content: View>: View {
    @Environment(\.pnTheme) private var theme
    let title: String?
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let title {
                Text(title.uppercased())
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(theme.foregroundSoft)
                    .padding(.horizontal, 4)
                    .accessibilityAddTraits(.isHeader)
            }
            VStack(spacing: 0) {
                Group { content }
            }
            .pnCard()
        }
    }
}
