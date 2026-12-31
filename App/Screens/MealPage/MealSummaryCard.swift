// SPDX-License-Identifier: MPL-2.0

import SwiftUI
import PocketNutritionCore
import PocketNutritionStrings

/// What the summary at the top of a meal's page shows (proposal E, design products/proposals/sheet-stack.md): the
/// meal within its day at rest, or the selected food alone against the day's targets. It reads like "Bilan du jour":
/// the same ring, the same chosen nutrients (`cardLines`), the same words (`nutrientLine`), and no percentage.
@MainActor
struct MealSummaryModel {
    struct Line: Identifiable {
        let key: String
        let name: String
        /// "37 g · 51 / 75 g" for the meal (its value, then the day's against the target), "5 / 75 g" for a food.
        let text: String
        /// Nil without a target to draw against.
        let bar: SummaryBar?
        let isLimit: Bool
        var id: String { key }
    }

    enum Headline: Equatable {
        /// "583 kcal ce repas", "≥ 583" when a food does not know its energy, "—" when none does.
        case meal(kcal: String)
        /// The food's name, and its kcal ("—" when unknown) when there is no ring to carry it.
        case food(name: String, kcal: String?)
    }

    let headline: Headline
    /// The kcal ring against the day's energy target; nil with targets off.
    let ring: SummaryBar?
    /// In the ring: the day's kcal left (or past the target), or the food's kcal.
    let center: String
    let caption: String
    let lines: [Line]

    var isFood: Bool {
        if case .food = headline { return true }
        return false
    }

    /// The meal within its day. `targets` is nil while daily targets are off or not in force.
    static func meal(
        dayMeals: [SavedMeal], slotMeals: [SavedMeal], targets: [DayTarget]?, chosen: [String], lang: String,
        s: AppTexts
    ) -> MealSummaryModel {
        let byKey = targetsByKey(targets)
        let energyReference = byKey["energyKcal"].flatMap { summaryReference(min: $0.min, max: $0.max) }
        let dayRecords = dayMeals.map(\.record)
        let mealRecords = slotMeals.map(\.record)
        let dayKcal = energySum(over: dayRecords)
        let mealKcal = energySum(over: mealRecords)
        let figure = kcalFigure(consumedKcal: dayKcal.total ?? 0, targetKcal: energyReference)
        let lines = cardLines(chosen, lang: lang).shown.map { key -> Line in
            let target = byKey[key]
            // A day or a meal with nothing yet is 0, not unknown, as on the day card.
            let day = nutrientSum(key, over: dayRecords)
            let meal = nutrientSum(key, over: mealRecords)
            let mealText = nutrientLine(
                lang: lang, nutrientKey: key, total: meal.total, minimum: meal.minimum, target: nil).text
            let dayLine = nutrientLine(
                lang: lang, nutrientKey: key, total: day.total, minimum: day.minimum, target: target.map { LineTarget(min: $0.min, max: $0.max) })
            return Line(
                key: key, name: NutrientDisplay.shortName(key, s),
                text: target == nil ? mealText : "\(mealText) · \(dayLine.text)",
                bar: dayLine.bar
                    ? mealInDayBar(
                        day: day.total ?? 0, meal: meal.total ?? 0, reference: target.flatMap { summaryReference(min: $0.min, max: $0.max) })
                    : nil,
                isLimit: dayLine.limit)
        }
        return MealSummaryModel(
            headline: .meal(kcal: formatWhole(mealKcal.rounded, lang: lang, minimum: mealKcal.minimum)),
            ring: mealInDayBar(day: dayKcal.total ?? 0, meal: mealKcal.total ?? 0, reference: energyReference),
            center: kcalFigureTexts(figure, eaten: dayKcal, lang: lang).kcal,
            caption: figure.kind == .beyond ? s.dayCardRingBeyond : s.dayCardRingRemaining,
            lines: lines)
    }

    /// One food alone against the day's targets. `nutrients` nil: its figures are not known yet.
    static func food(
        name: String, nutrients: MealNutrients?, targets: [DayTarget]?, chosen: [String], lang: String, s: AppTexts
    ) -> MealSummaryModel {
        let byKey = targetsByKey(targets)
        let energyReference = byKey["energyKcal"].flatMap { summaryReference(min: $0.min, max: $0.max) }
        let kcal = nutrients?.nutrients["energyKcal"].map { roundHalfUp($0) }
        let lines = cardLines(chosen, lang: lang).shown.map { key -> Line in
            let target = byKey[key]
            let total = nutrients?.nutrients[key]
            let line = nutrientLine(
                lang: lang, nutrientKey: key, total: total, target: target.map { LineTarget(min: $0.min, max: $0.max) })
            return Line(
                key: key, name: NutrientDisplay.shortName(key, s), text: line.text,
                bar: line.bar
                    ? foodBar(food: total ?? 0, reference: target.flatMap { summaryReference(min: $0.min, max: $0.max) })
                    : nil,
                isLimit: line.limit)
        }
        let ring = foodBar(food: Double(kcal ?? 0), reference: energyReference)
        return MealSummaryModel(
            headline: .food(name: name, kcal: ring == nil && nutrients != nil ? formatKcal(kcal, lang: lang) : nil),
            ring: ring,
            center: formatWhole(kcal, lang: lang),
            caption: nutrients == nil ? s.slotFoodsComputing : "kcal",
            lines: lines)
    }

    private static func targetsByKey(_ targets: [DayTarget]?) -> [String: DayTarget] {
        Dictionary((targets ?? []).map { ($0.nutrientKey, $0) }, uniquingKeysWith: { first, _ in first })
    }
}

/// The summary card: the ring and the lines beside it, outlined in leaf while it shows one food.
struct MealSummaryCard: View {
    @Environment(\.pnTheme) private var theme
    let model: MealSummaryModel

    private var lang: String { LanguageSettings.shared.effective }

    var body: some View {
        HStack(alignment: .center, spacing: 18) {
            if let ring = model.ring {
                SummaryRing(bar: ring, center: model.center, caption: model.caption)
                    .frame(width: 100, height: 100)
            }
            VStack(alignment: .leading, spacing: 8) {
                headline
                ForEach(model.lines) { line in
                    VStack(spacing: 4) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(line.name).font(.footnote).foregroundStyle(theme.foreground)
                            Spacer(minLength: 6)
                            Text(figures: line.text)
                                .font(.footnote)
                                .foregroundStyle(model.isFood ? theme.tint : theme.foregroundSoft)
                                .monospacedDigit()
                                .lineLimit(1)
                        }
                        if let bar = line.bar { SummaryLineBar(bar: bar, isLimit: line.isLimit) }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .pnCard()
        .overlay {
            if model.isFood {
                RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(PnColor.brandLeaf, lineWidth: 1.5)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(model.isFood ? "meal-summary-food" : "meal-summary")
    }

    @ViewBuilder
    private var headline: some View {
        switch model.headline {
        case .meal(let kcal):
            (Text(figures: kcal)
                .font(.system(model.ring == nil ? .title : .title3, design: .serif))
                .foregroundStyle(theme.foreground)
                + Text(" " + Strings.active.mealPageMealKcal)
                .font(.footnote)
                .foregroundStyle(theme.foregroundSoft))
                .monospacedDigit()
        case .food(let name, let kcal):
            HStack(alignment: .firstTextBaseline) {
                Text(name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(theme.accent)
                    .lineLimit(2)
                if let kcal {
                    Spacer(minLength: 6)
                    Text(figures: kcal)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(theme.foreground)
                        .monospacedDigit()
                }
            }
        }
    }
}

/// The kcal ring: the cream track, the day's part pale, the meal's or the food's part in leaf.
private struct SummaryRing: View {
    @Environment(\.pnTheme) private var theme
    let bar: SummaryBar
    let center: String
    let caption: String

    private static let lineWidth: CGFloat = 9

    var body: some View {
        ZStack {
            Circle().stroke(theme.surfaceSoft, lineWidth: Self.lineWidth)
            Circle()
                .trim(from: 0, to: bar.rest)
                .stroke(PnColor.brandLeaf.opacity(0.3), style: StrokeStyle(lineWidth: Self.lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Circle()
                .trim(from: bar.partStart, to: bar.partEnd)
                .stroke(PnColor.brandLeaf, style: StrokeStyle(lineWidth: Self.lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                Text(figures: center)
                    .font(.system(.title2, design: .serif))
                    .foregroundStyle(theme.foreground)
                    .monospacedDigit()
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                Text(caption)
                    .font(.caption2)
                    .foregroundStyle(theme.foregroundSoft)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .padding(.horizontal, 12)
        }
        .padding(Self.lineWidth / 2)
        .animation(.easeOut(duration: 0.25), value: bar)
        .accessibilityElement(children: .combine)
    }
}

/// A line's thin bar: the day's part pale, the meal's or the food's part in leaf (ink against a limit).
private struct SummaryLineBar: View {
    @Environment(\.pnTheme) private var theme
    let bar: SummaryBar
    let isLimit: Bool

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            ZStack(alignment: .leading) {
                Capsule().fill(theme.surfaceSoft)
                Capsule().fill(PnColor.brandLeaf.opacity(0.3)).frame(width: bar.rest * width)
                Capsule()
                    .fill(isLimit ? theme.foreground : PnColor.brandLeaf)
                    .frame(width: max(0, bar.partEnd - bar.partStart) * width)
                    .offset(x: bar.partStart * width)
            }
        }
        .frame(height: 4)
        .animation(.easeOut(duration: 0.25), value: bar)
        .accessibilityHidden(true)
    }
}
