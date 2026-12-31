// SPDX-License-Identifier: MPL-2.0

import SwiftUI
import PocketNutritionCore
import PocketNutritionStrings

/// What "Bilan du jour" shows (meal-logging topics 1 and 1b): the key figure, then the chosen nutrients'
/// lines as `card-lines` picks them and `nutrient-line` words them.
///
/// The chosen nutrients are Nutriments affichés (`NutrientsShownStore`): the targets' watch list when daily
/// targets are on, the person's own list (the three macros until changed) when they are off.
@MainActor
struct DayCardModel {
    struct Line: Identifiable {
        let key: String
        let name: String
        let value: NutrientLine
        /// How far the bar fills, 0…1 (day-progress's percent, capped); nil without a bar.
        let fill: Double?
        var id: String { key }
    }

    let figure: KcalFigure
    /// The figure's numbers as they print: "≥" on a minimum, "—" when unknown (`kcalFigureTexts`).
    let kcalText: String
    let consumedText: String
    let lines: [Line]
    let layout: CardLines.Layout
    /// "Voir les 4 autres", nil when every chosen nutrient fits.
    let more: String?
    /// Targets are on: the card opens Détail du jour.
    let opensDetail: Bool

    /// - Parameters:
    ///   - targets: the day's targets when daily targets are on, nil when they are off.
    ///   - chosen: the nutrients to show, in order.
    init(meals: [SavedMeal], targets: [DayTarget]?, chosen: [String], lang: String, s: AppTexts) {
        let records = meals.map(\.record)
        let eaten = energySum(over: records)
        let byKey = Dictionary((targets ?? []).map { ($0.nutrientKey, $0) }, uniquingKeysWith: { first, _ in first })
        let energyTarget = byKey["energyKcal"].flatMap { $0.min ?? $0.max }
        figure = kcalFigure(consumedKcal: eaten.total ?? 0, targetKcal: energyTarget)
        (kcalText, consumedText) = kcalFigureTexts(figure, eaten: eaten, lang: lang)

        let picked = cardLines(chosen, lang: lang)
        let progress = Dictionary(
            dayProgress((targets ?? []).map(\.progressTarget), meals: journalNutrients(records), keys: picked.shown)
                .map { ($0.nutrientKey, $0) },
            uniquingKeysWith: { first, _ in first })
        lines = picked.shown.map { key in
            let target = byKey[key].map { LineTarget(min: $0.min, max: $0.max) }
            // A day with no meal yet is 0, not unknown; a day whose meals all lack the nutrient is unknown.
            let sum = nutrientSum(key, over: records)
            let value = nutrientLine(
                lang: lang, nutrientKey: key, total: sum.total, minimum: sum.minimum, target: target)
            let fill = value.bar ? min(Double(progress[key]?.percent ?? 0) / 100, 1) : nil
            return Line(key: key, name: NutrientDisplay.shortName(key, s), value: value, fill: fill)
        }
        layout = picked.layout
        more = picked.more
        opensDetail = targets != nil
    }
}

/// "Bilan du jour": the ring and the macro bars with targets on, the eaten kcal and grams without, then the
/// compact lines past three nutrients, capped at six, and "Voir les N autres".
struct DayCardView: View {
    @Environment(\.pnTheme) private var theme
    let model: DayCardModel
    let openDetail: () -> Void

    private var lang: String { LanguageSettings.shared.effective }
    private var hasRing: Bool { model.figure.ringFraction != nil }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if model.opensDetail {
                Button(action: openDetail) { summary.contentShape(Rectangle()) }
                    .buttonStyle(.plain)
                    .accessibilityHint(Strings.active.dayCardOpenDetailA11y)
                    .accessibilityIdentifier("day-card")
            } else {
                summary.accessibilityIdentifier("day-card")
            }
            if let more = model.more {
                Divider().overlay(theme.hairline)
                Button(action: openDetail) {
                    HStack {
                        Text(more).font(.subheadline.weight(.semibold)).foregroundStyle(theme.accent)
                        Spacer()
                        Image(systemName: "chevron.right").font(.footnote.weight(.semibold))
                            .foregroundStyle(theme.tint)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("day-card-more")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .pnCard()
    }

    @ViewBuilder
    private var summary: some View {
        if hasRing && model.layout == .compact {
            ringCompact
        } else if hasRing {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .center, spacing: 18) {
                    ring
                    VStack(alignment: .leading, spacing: 4) {
                        Text(Strings.active.dayCardConsumed).font(.footnote).foregroundStyle(theme.foregroundSoft)
                        consumedOverTarget
                    }
                    Spacer(minLength: 0)
                    chevron
                }
                if !model.lines.isEmpty {
                    Divider().overlay(theme.hairline)
                    inlineLines
                }
            }
            .padding(16)
        } else {
            consumedSummary
        }
    }

    // MARK: - Targets on

    /// Topic 1's compact card: the ring, then consumed / target and up to three bars beside it.
    private var ringCompact: some View {
        HStack(alignment: .center, spacing: 18) {
            ring
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline) {
                    consumedOverTarget
                    Spacer(minLength: 4)
                    if model.opensDetail { chevron }
                }
                ForEach(model.lines) { line in
                    VStack(spacing: 4) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(line.name).font(.footnote).foregroundStyle(theme.foreground)
                            Spacer(minLength: 6)
                            Text(figures: line.value.text).font(.footnote).foregroundStyle(theme.foregroundSoft).monospacedDigit()
                        }
                        if let fill = line.fill { LineBar(fill: fill, isLimit: line.value.limit) }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .padding(16)
    }

    private var ring: some View {
        let s = Strings.active
        let figure = model.figure
        let kcal = model.kcalText
        let target = formatKcal(figure.targetKcal ?? 0, lang: lang)
        return ZStack {
            KcalRing(fraction: figure.ringFraction ?? 0, lineWidth: 9)
            VStack(spacing: 0) {
                Text(figures: kcal)
                    .font(.system(.title2, design: .serif))
                    .foregroundStyle(theme.foreground)
                    .monospacedDigit()
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                Text(figure.kind == .beyond ? s.dayCardRingBeyond : s.dayCardRingRemaining)
                    .font(.caption2)
                    .foregroundStyle(theme.foregroundSoft)
            }
            .padding(.horizontal, 12)
        }
        .frame(width: 100, height: 100)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(figure.kind == .beyond
            ? s.dayCardRingA11yBeyond(kcal: kcal, target: target)
            : s.dayCardRingA11yRemaining(kcal: kcal, target: target))
    }

    /// "1 215 / 2 100 kcal", the eaten figure in serif.
    private var consumedOverTarget: some View {
        let figure = model.figure
        return (Text(figures: model.consumedText)
            .font(.system(.title3, design: .serif))
            .foregroundStyle(theme.foreground)
            + Text(figures: " / \(formatKcal(figure.targetKcal ?? 0, lang: lang))")
            .font(.footnote)
            .foregroundStyle(theme.foregroundSoft))
            .monospacedDigit()
    }

    private var chevron: some View {
        Image(systemName: "chevron.right")
            .font(.footnote.weight(.semibold))
            .foregroundStyle(theme.foregroundSoft)
            .accessibilityHidden(true)
    }

    // MARK: - Targets off

    /// "Consommé aujourd'hui", the kcal large, then grams in three columns, or the lines past three nutrients
    /// (or once a line has a target to draw against).
    private var consumedSummary: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(Strings.active.dayCardConsumedToday).font(.footnote).foregroundStyle(theme.foregroundSoft)
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(figures: model.consumedText)
                            .font(.system(size: 46, weight: .regular, design: .serif))
                            .foregroundStyle(theme.foreground)
                            .monospacedDigit()
                            .minimumScaleFactor(0.6)
                            .lineLimit(1)
                        Text("kcal").font(.title3).foregroundStyle(theme.foregroundSoft)
                    }
                    .accessibilityElement(children: .combine)
                }
                Spacer(minLength: 0)
                if model.opensDetail { chevron }
            }
            if model.layout == .compact && model.lines.allSatisfy({ $0.fill == nil }) {
                columns
            } else if !model.lines.isEmpty {
                Divider().overlay(theme.hairline)
                inlineLines
            }
        }
        .padding(16)
    }

    /// Up to three nutrients side by side: "62 g" over "Protéines".
    private var columns: some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(Array(model.lines.enumerated()), id: \.element.id) { index, line in
                HStack(spacing: 0) {
                    if index > 0 {
                        Rectangle().fill(theme.hairline).frame(width: 1).padding(.trailing, 14)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(figures: line.value.text).font(.title3.weight(.medium)).foregroundStyle(theme.foreground)
                            .monospacedDigit()
                        Text(line.name).font(.caption).foregroundStyle(theme.foregroundSoft)
                    }
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: - Lines

    /// One line per nutrient: name, a thin bar only when a target exists, value.
    private var inlineLines: some View {
        VStack(spacing: 10) {
            ForEach(model.lines) { line in
                HStack(spacing: 12) {
                    Text(line.name)
                        .font(.subheadline)
                        .foregroundStyle(theme.foreground)
                        .lineLimit(1)
                        .frame(width: 92, alignment: .leading)
                    if let fill = line.fill {
                        LineBar(fill: fill, isLimit: line.value.limit)
                    } else {
                        Spacer(minLength: 0)
                    }
                    Text(figures: line.value.text)
                        .font(.footnote)
                        .foregroundStyle(theme.foregroundSoft)
                        .monospacedDigit()
                        .lineLimit(1)
                        .fixedSize()
                        // One value column, so the bars start and end together; a limit's longer text
                        // ("0,5 g · limite 5 g") takes from its own bar only.
                        .frame(minWidth: 96, alignment: .trailing)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}

/// A line's thin bar: leaf green against a goal, ink against a limit, never red.
private struct LineBar: View {
    @Environment(\.pnTheme) private var theme
    let fill: Double
    let isLimit: Bool

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(theme.surfaceSoft)
                Capsule()
                    .fill(isLimit ? theme.foreground : PnColor.brandLeaf)
                    .frame(width: max(0, min(fill, 1)) * proxy.size.width)
            }
        }
        .frame(height: 4)
        .accessibilityHidden(true)
    }
}

/// The kcal ring: a cream track and the eaten arc in leaf green, full past the target. Also the small glyph
/// of the key-figure line.
struct KcalRing: View {
    @Environment(\.pnTheme) private var theme
    let fraction: Double
    let lineWidth: CGFloat

    var body: some View {
        ZStack {
            Circle().stroke(theme.surfaceSoft, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: max(0, min(fraction, 1)))
                .stroke(PnColor.brandLeaf, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .padding(lineWidth / 2)
        .accessibilityHidden(true)
    }
}
