// SPDX-License-Identifier: MPL-2.0

import SwiftUI
import PocketNutritionCore

/// A dish, edited in place (meal-logging topic 4, step 6): its name (pencil), its servings (stepper), its
/// foods with their portion and kcal, "Ajouter un ingrédient", then its kcal per portion with P/G/L.
/// Foods are added, re-weighed and removed in the add screen's dish mode (a tap on a food opens it there,
/// on that food); a long press removes one here too. The star and "•••" (Dupliquer, Supprimer) sit in the
/// bar.
///
/// "Ajouter au dîner · 19:30" adds one portion to a meal, in the slot of the current time; "Choisir un
/// autre repas" picks another slot, today at its usual time.
///
/// Every kcal on this screen is the API's answer for the dish's foods, asked when the screen shows and
/// whenever the foods change; the dish keeps its kcal per portion from it (`Dish.kcalPerPortion`).
struct DishDetailView: View {
    @Environment(\.pnTheme) private var theme
    @Environment(\.pnHeader) private var header
    private static let sidePadding: CGFloat = 16
    private static let spacing: CGFloat = 16

    let dishId: UUID
    /// The dish was added to a meal of today.
    var onAddedToMeal: () -> Void = {}

    @Environment(MealShortcutsStore.self) private var shortcuts
    @Environment(SlotFoodEditor.self) private var slotFoods
    @Environment(\.dismiss) private var dismiss

    /// The API's answer, food for food, for `answeredItems`.
    @State private var profiles: [NutritionalProfile]?
    @State private var answeredItems: [DishItem] = []
    @State private var loadError: String?
    @State private var isRenaming = false
    @State private var newName = ""
    @State private var isConfirmingDelete = false
    @State private var editor: Editor?
    @State private var slot = mealSlot(for: Date())

    /// What the add screen opens on in dish mode: the search, or one of the dish's foods.
    private enum Editor: Identifiable {
        case add
        case item(UUID)

        var id: String {
            switch self {
            case .add: "add"
            case .item(let id): id.uuidString
            }
        }
    }

    var body: some View {
        if let dish = shortcuts.dish(dishId) {
            content(dish)
        } else {
            // Deleted: nothing left to show.
            Color.clear.onAppear { dismiss() }
        }
    }

    private func content(_ dish: Dish) -> some View {
        let t = Strings.active
        return ScrollView {
            VStack(alignment: .leading, spacing: Self.spacing) {
                titleRow(dish)
                servingsCard(dish)
                VStack(alignment: .leading, spacing: 8) {
                    Text(t.dishesIngredientsHeader.uppercased())
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(theme.foregroundSoft)
                        .padding(.horizontal, 4)
                        .accessibilityAddTraits(.isHeader)
                    foodsCard(dish)
                    // A food imported by its name only says why it is flagged, once for the dish.
                    if dish.items.contains(where: \.toCheck) {
                        Text(t.dishFileLabelFallback)
                            .font(.footnote)
                            .foregroundStyle(theme.foregroundSoft)
                            .padding(.horizontal, 4)
                            .accessibilityIdentifier("dish-to-check-note")
                    }
                }
                totalCard(dish)
                if let loadError {
                    Text(t.errorsPrefix(loadError)).font(.footnote).foregroundStyle(theme.onBadSoft)
                }
            }
            .padding(.horizontal, Self.sidePadding)
            .padding(.bottom, 24)
            .pnHeaderBand(overlapsCard: false)
        }
        .pnScreen()
        .pnBackControl()
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            PnBarControls {
                ToolbarItemGroup(placement: .primaryAction) {
                    starButton(dish)
                    menu(dish)
                }
            }
        }
        .safeAreaInset(edge: .bottom) { addToMealBar(dish) }
        .task(id: dish.items) { await analyse(dish) }
        .fullScreenCover(item: $editor) { target in
            switch target {
            case .add: MealBuilderView(dish: dish)
            case .item(let id): MealBuilderView(dish: dish, openItem: id)
            }
        }
        .alert(t.dishesRenameA11y, isPresented: $isRenaming) {
            TextField(t.dishNameField, text: $newName)
            Button(t.searchCancel, role: .cancel) {}
            Button(t.dishSave) { shortcuts.rename(dish.id, to: newName) }
        }
        .alert(t.dishesDeleteConfirm(dish.name), isPresented: $isConfirmingDelete) {
            Button(t.dishesDelete, role: .destructive) {
                shortcuts.delete(dish.id)
                dismiss()
            }
            Button(t.searchCancel, role: .cancel) {}
        } message: {
            Text(t.dishesDeleteBody)
        }
    }

    // MARK: - Name and servings

    private func titleRow(_ dish: Dish) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(dish.name)
                .font(.system(.largeTitle, design: .serif))
                .foregroundStyle(header.foreground)
                .accessibilityAddTraits(.isHeader)
            Button {
                newName = dish.name
                isRenaming = true
            } label: {
                Image(systemName: "pencil")
                    .font(.title3)
                    .foregroundStyle(header.tint)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Strings.active.dishesRenameA11y)
            .accessibilityIdentifier("dish-rename")
        }
        .padding(.top, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .pnHeaderBlock(bleed: Self.sidePadding, below: Self.spacing, overlapsCard: true)
    }

    /// "Pour   − 1 portion +".
    private func servingsCard(_ dish: Dish) -> some View {
        let t = Strings.active
        let set: (Int) -> Void = { shortcuts.setServings(of: dish.id, to: min(99, max(1, $0))) }
        return HStack {
            Text(t.dishesServingsLabel).font(.body).foregroundStyle(theme.foreground)
            Spacer()
            HStack(spacing: 4) {
                Button { set(dish.servings - 1) } label: {
                    Image(systemName: "minus").frame(width: 36, height: 36).contentShape(Rectangle())
                }
                .disabled(dish.servings <= 1)
                .accessibilityLabel(t.portionDecrease)
                Text(t.dishesServings(dish.servings))
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                    .frame(minWidth: 84)
                Button { set(dish.servings + 1) } label: {
                    Image(systemName: "plus").frame(width: 36, height: 36).contentShape(Rectangle())
                }
                .accessibilityLabel(t.portionIncrease)
            }
            .buttonStyle(.plain)
            .foregroundStyle(theme.foreground)
            .padding(.horizontal, 6)
            .background(theme.surfaceSoft, in: Capsule())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(t.dishesServingsLabel)
            .accessibilityValue(t.dishesServings(dish.servings))
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: set(dish.servings + 1)
                case .decrement: set(dish.servings - 1)
                @unknown default: break
                }
            }
            .accessibilityIdentifier("dish-servings")
        }
        .padding(.leading, 16)
        .padding(.trailing, 8)
        .padding(.vertical, 8)
        .pnCard()
    }

    // MARK: - Foods

    private func foodsCard(_ dish: Dish) -> some View {
        let t = Strings.active
        return VStack(spacing: 0) {
            ForEach(Array(dish.items.enumerated()), id: \.element.id) { index, item in
                if index > 0 { Divider().overlay(theme.hairline).padding(.leading, 16) }
                Button { editor = .item(item.id) } label: { foodRow(item, profile: profile(of: item, in: dish)) }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button(t.mealBuilderRemove, role: .destructive) { remove(item, from: dish) }
                    }
                    .accessibilityAction(named: t.mealBuilderRemove) { remove(item, from: dish) }
            }
            if !dish.items.isEmpty { Divider().overlay(theme.hairline).padding(.leading, 16) }
            Button { editor = .add } label: {
                Label(t.dishesAddIngredient, systemImage: "plus")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(theme.tint)
                    .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                    .padding(.horizontal, 16)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("dish-add-ingredient")
        }
        .pnCard()
    }

    /// `profile` is the answer for the dish as it is now, nil while that answer is pending.
    private func foodRow(_ item: DishItem, profile: NutritionalProfile?) -> some View {
        let kcal = profile?.totals.energyKcal
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(item.label)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(theme.foreground)
                    if item.toCheck {
                        Text(Strings.active.dishesToCheck)
                            .font(.caption2.weight(.medium))
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(theme.warnSoft)
                            .foregroundStyle(theme.onWarnSoft)
                            .clipShape(Capsule())
                            .accessibilityIdentifier("dish-food-to-check")
                    }
                }
                Text(Self.portionText(item))
                    .font(.caption)
                    .foregroundStyle(theme.foregroundSoft)
                if profile?.isIncomplete == true { IncompleteNote() }
            }
            Spacer(minLength: 8)
            Text(kcal.map { "\(roundHalfUp($0)) kcal" } ?? "—")
                .font(.subheadline)
                .foregroundStyle(kcal == nil ? theme.foregroundSoft : theme.foreground)
                .monospacedDigit()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    /// "100 g", "200 mL", "58 g · bouilli": the food's quantity in its own unit, and its cooking unless raw.
    static func portionText(_ item: DishItem) -> String {
        let lang = LanguageSettings.shared.effective
        let quantity = "\(formatNumber(item.quantity, lang: lang)) \(item.unit == "ml" ? "mL" : "g")"
        guard !item.cookingMethod.isEmpty, item.cookingMethod != "raw" else { return quantity }
        return "\(quantity) · \(Strings.active.cookingMethod(item.cookingMethod).lowercased())"
    }

    private func profile(of item: DishItem, in dish: Dish) -> NutritionalProfile? {
        guard let profiles, answeredItems == dish.items, let index = dish.items.firstIndex(of: item),
              index < profiles.count
        else { return nil }
        return profiles[index]
    }

    private func remove(_ item: DishItem, from dish: Dish) {
        shortcuts.updateItems(of: dish.id, to: dish.items.filter { $0.id != item.id })
    }

    // MARK: - Total

    /// "357 kcal la portion" and "P 34 g · G 10 g · L 19 g", one portion of the API's answer. The macros go under
    /// the figure when the line is too narrow for both (English on a 375 pt phone cut "F 14 g" in two).
    private func totalCard(_ dish: Dish) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                totalFigure(dish)
                Spacer(minLength: 8)
                totalMacros(dish)
            }
            VStack(alignment: .leading, spacing: 4) {
                totalFigure(dish)
                totalMacros(dish)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(16)
        .background(theme.totalBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("dish-total")
    }

    private func totalFigure(_ dish: Dish) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(figures: formatWhole(
                dish.portionKcal.rounded, lang: LanguageSettings.shared.effective, minimum: dish.kcalIsMinimum))
                .font(.system(.title, design: .serif))
                .foregroundStyle(theme.totalForeground)
                .monospacedDigit()
            Text(Strings.active.dishesKcalPerPortion)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(theme.totalForeground)
        }
        .fixedSize()
    }

    @ViewBuilder
    private func totalMacros(_ dish: Dish) -> some View {
        let share = 1 / Double(dish.servings)
        if let dishMacros = answeredMacros(dish) {
            Text(figures: macroSummaryText(
                protein: dishMacros.proteinG.scaled(by: share), carbs: dishMacros.carbohydratesG.scaled(by: share),
                fat: dishMacros.fatG.scaled(by: share), lang: LanguageSettings.shared.effective))
                .font(.caption)
                .foregroundStyle(theme.totalForegroundSoft)
                .fixedSize()
        } else if profiles == nil && loadError == nil && !dish.items.isEmpty {
            ProgressView().controlSize(.small).tint(theme.totalForegroundSoft)
        }
    }

    /// The whole dish's macros, nil while its answer is pending or when the API could compute none of its foods.
    private func answeredMacros(_ dish: Dish) -> MacroSums? {
        guard let profiles, answeredItems == dish.items, !profiles.countable.isEmpty else { return nil }
        return MacroSums(profiles.map(\.totals))
    }

    /// Asks the API for the dish's foods and keeps its kcal per portion from the answer.
    private func analyse(_ dish: Dish) async {
        let items = dish.items
        guard !items.isEmpty else {
            profiles = []
            answeredItems = items
            return
        }
        do {
            let answer = try await DishNutrition.analyse(items)
            guard !Task.isCancelled else { return }
            profiles = answer
            answeredItems = items
            loadError = nil
            shortcuts.cacheKcal(
                of: dish.id, total: DishNutrition.kcalTotal(answer), answeredItems: items,
                answeredServings: shortcuts.dish(dish.id)?.servings ?? dish.servings)
        } catch {
            guard !Task.isCancelled else { return }
            loadError = Strings.active.failureText(error)
        }
    }

    // MARK: - Bar

    private func starButton(_ dish: Dish) -> some View {
        let t = Strings.active
        let isStarred = shortcuts.isFavourite(MealShortcutsStore.dishKey(dish.id))
        return Button { shortcuts.toggleFavourite(dish: dish.id) } label: {
            Image(systemName: isStarred ? "star.fill" : "star")
                .foregroundStyle(isStarred ? PnColor.brandCarrot : header.barIcon)
        }
        .pnBarControl(icon: true)
        .accessibilityLabel(isStarred ? t.addScreenFavouriteRemove : t.addScreenFavouriteAdd)
        .accessibilityValue(dish.name)
        .accessibilityIdentifier("dish-star")
    }

    private func menu(_ dish: Dish) -> some View {
        let t = Strings.active
        return Menu {
            Button {
                shortcuts.duplicate(dish.id, name: t.dishesDuplicateName(dish.name))
            } label: {
                Label(t.dishesDuplicate, systemImage: "plus.square.on.square")
            }
            Button(role: .destructive) {
                isConfirmingDelete = true
            } label: {
                Label(t.dishesDelete, systemImage: "trash")
            }
        } label: {
            Image(systemName: "ellipsis").foregroundStyle(header.barIcon).pnBarMenuLabel()
        }
        .accessibilityLabel(t.dishMenuA11y)
        .accessibilityIdentifier("dish-menu")
    }

    // MARK: - Add to a meal

    /// "Ajouter au dîner · 19:30", then "Choisir un autre repas".
    private func addToMealBar(_ dish: Dish) -> some View {
        let t = Strings.active
        let date = dishMealDate(slot: slot, now: Date())
        return VStack(spacing: 8) {
            Button {
                addToMeal(dish, at: date)
            } label: {
                Text("\(t.mealSlotAddTo(slot)) · \(Self.time(date))")
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(dish.items.isEmpty)
            .accessibilityIdentifier("dish-add-to-meal")
            Menu {
                ForEach(MealSlot.allCases.sorted { $0.order < $1.order }, id: \.self) { candidate in
                    Button {
                        slot = candidate
                    } label: {
                        if candidate == slot {
                            Label(t.mealSlotName(candidate), systemImage: "checkmark")
                        } else {
                            Text(t.mealSlotName(candidate))
                        }
                    }
                }
            } label: {
                Text(t.dishesChooseOtherMeal)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(theme.tint)
                    .frame(minHeight: 32)
            }
            // Breakfast first, as in the add screen's title, although the menu opens upwards.
            .menuOrder(.fixed)
            .accessibilityIdentifier("dish-other-meal")
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background(theme.cardBackground.ignoresSafeArea(edges: .bottom))
    }

    /// "19:30" in French, "7:30 PM" in English: the app's language, not the phone's.
    private static func time(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = .app
        formatter.timeStyle = .short
        formatter.dateStyle = .none
        return formatter.string(from: date)
    }

    /// One portion of the dish, each food saved at once in the slot and computed by the
    /// editor, with the snackbar's "Annuler" on Aujourd'hui.
    private func addToMeal(_ dish: Dish, at date: Date) {
        let items = dish.portion().enumerated().map { index, item in
            item.row(id: "\(item.id.uuidString)-\(index)").resized(to: item.quantity).asMealItem()
        }
        slotFoods.add(items, to: slot, on: date, at: date)
        shortcuts.markUsed(dish.id)
        onAddedToMeal()
    }
}
