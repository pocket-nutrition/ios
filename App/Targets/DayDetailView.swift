// SPDX-License-Identifier: MPL-2.0

import Charts
import PocketNutritionCore
import PocketNutritionStrings
import SwiftUI

/// Every nutrient of one day against its target (spec 05 §6), with its coverage and the meals that contributed
/// most: the nutrients shown on the day card first, in the person's order (Nutriments affichés), then the rest
/// by group. Reached by tapping the day's rings, the day card or its "Voir les N autres"; the week and the
/// trends are one level further down.
struct DayDetailView: View {
    @Environment(\.pnTheme) private var theme
    let day: String
    let reader: TargetsReader

    @Environment(\.dismiss) private var dismiss
    @Environment(NutrientsShownStore.self) private var nutrientsShown
    @AppStorage(TargetsFeature.defaultsKey) private var isTargetsEnabled = TargetsFeature.defaultEnabled

    var body: some View {
        let s = Strings.active
        let lang = LanguageSettings.shared.effective
        let outcome = reader.outcome(on: day)
        let byKey = Dictionary(outcome.targets.map { ($0.nutrientKey, $0) }, uniquingKeysWith: { a, _ in a })
        let progress = Dictionary(
            reader.progress(on: day, keys: NutrientTotals.keys).map { ($0.nutrientKey, $0) },
            uniquingKeysWith: { a, _ in a })

        NavigationStack {
            List {
                Section {
                    NavigationLink(s.weekTitle) { WeekView(day: day, reader: reader) }
                    NavigationLink(s.trendsTitle) { TrendsView(day: day, reader: reader) }
                    NavigationLink(s.targetsExplanationTitle) { ExplanationView(day: day, reader: reader) }
                }
                .listRowBackground(theme.cardBackground)
                if !chosen.isEmpty {
                    Section(s.nutrientsShownTitle) {
                        ForEach(chosen, id: \.self) { key in
                            if let p = progress[key] {
                                row(p, target: byKey[key], s: s, lang: lang)
                            }
                        }
                    }
                }
                ForEach(NutrientDisplay.groups(s), id: \.title) { group in
                    let rest = group.keys.filter { !chosen.contains($0) }
                    if !rest.isEmpty {
                        Section(group.title) {
                            ForEach(rest, id: \.self) { key in
                                if let p = progress[key] {
                                    row(p, target: byKey[key], s: s, lang: lang)
                                }
                            }
                        }
                    }
                }
                Section {
                    Text(s.targetsNotMedicalAdvice).font(.footnote).foregroundStyle(theme.foregroundSoft)
                }
                .listRowBackground(theme.cardBackground)
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .pnListHeaderBand(overlapsCard: false, inlineTitle: true)
            .pnScreen()
            .pnSheetBar()
            .navigationTitle(s.dayDetailTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                PnBarControls {
                    ToolbarItem(placement: .confirmationAction) {
                        Button(s.aboutClose) { dismiss() }.pnBarControl()
                    }
                }
            }
        }
    }

    /// The day card's nutrients, in the person's order.
    private var chosen: [String] {
        nutrientsShown.chosen(targets: reader.targets, isTargetsEnabled: isTargetsEnabled)
    }

    private func row(_ p: NutrientProgress, target: DayTarget?, s: AppTexts, lang: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(s.nutrientName(p.nutrientKey)).font(.subheadline.weight(.medium)).foregroundStyle(theme.foreground)
                Spacer()
                // "inconnu" only when meals exist and none knows it; a day with no meal yet reads "–", as on Android.
                Text(p.total.map { minimumText(NutrientDisplay.format($0, unit: p.unit, lang: lang), minimum: p.isMinimum) } ?? (p.isUnknown ? s.dayDetailUnknownValue : "–"))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(theme.foreground)
                    .monospacedDigit()
            }
            HStack(spacing: 6) {
                if let target, p.status != .noTarget {
                    // The row is sodium in mg, so its target is too; the salt line below converts.
                    Text("\(s.dayDetailTarget) \(NutrientDisplay.targetText(target, lang: lang, asSalt: false))")
                    // Unknown is never "0 % · under target": the value above already reads "unknown".
                    if !p.isUnknown {
                        if let percent = p.percent { Text("· \(percent) %") }
                        Text("· \(s.statusName(p.status))")
                    }
                } else {
                    Text(s.targetsKindNone)
                }
            }
            .font(.caption)
            .foregroundStyle(theme.foregroundSoft)
            if NutrientDisplay.isSalt(p.nutrientKey), let salt = NutrientDisplay.ringTotal(p, lang: lang) {
                Text("\(s.nutrientsSalt) \(salt)")
                    .font(.caption).foregroundStyle(theme.foregroundSoft)
            }
            if p.totalMeals > 0 && !p.isFullyCovered {
                Text(s.targetsCoverage(known: p.knownMeals, total: p.totalMeals)).font(.caption).foregroundStyle(theme.foregroundSoft)
            }
            if p.aboveUpperLimit, let ul = target?.upperLimit {
                Text(s.targetsAboveUpperLimit(NutrientDisplay.format(ul, unit: p.unit, lang: lang)))
                    .font(.caption).foregroundStyle(theme.foregroundSoft)
            }
            let top = reader.topContributors(for: p.nutrientKey, on: day)
            if !top.isEmpty {
                VStack(alignment: .leading, spacing: 1) {
                    Text(s.dayDetailTopContributors).font(.caption2.weight(.semibold))
                    ForEach(Array(top.enumerated()), id: \.offset) { _, item in
                        Text("\(item.label) · \(NutrientDisplay.format(item.value, unit: p.unit, lang: lang))")
                            .font(.caption2).lineLimit(1)
                    }
                }
                .foregroundStyle(theme.foregroundSoft)
            }
            if NutrientDisplay.weeklyKeys.contains(p.nutrientKey) {
                NavigationLink(s.dayDetailReadWeekly) { WeekView(day: day, reader: reader) }
                    .font(.caption.weight(.medium))
                    .foregroundStyle(theme.tint)
            }
        }
        .padding(.vertical, 2)
        .listRowBackground(theme.cardBackground)
    }
}

/// The 7 days ending on a day: each nutrient's average, against the targets of each day.
struct WeekView: View {
    @Environment(\.pnTheme) private var theme
    let day: String
    let reader: TargetsReader

    var body: some View {
        let s = Strings.active
        let lang = LanguageSettings.shared.effective
        let averages = Dictionary(reader.week(ending: day, keys: NutrientTotals.keys).map { ($0.nutrientKey, $0) }, uniquingKeysWith: { a, _ in a })
        List {
            ForEach(NutrientDisplay.groups(s), id: \.title) { group in
                Section(group.title) {
                    ForEach(group.keys, id: \.self) { key in
                        if let a = averages[key] {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(s.nutrientName(key)).font(.subheadline)
                                    Text(s.weekDaysWithData(a.daysWithData)).font(.caption2).foregroundStyle(theme.foregroundSoft)
                                }
                                Spacer()
                                VStack(alignment: .trailing, spacing: 2) {
                                    Text(a.averageTotal.map { NutrientDisplay.format($0, unit: a.unit, lang: lang) } ?? "–")
                                        .font(.subheadline.weight(.semibold)).monospacedDigit()
                                    if let percent = a.averagePercent {
                                        Text("\(percent) %").font(.caption).foregroundStyle(theme.foregroundSoft)
                                    }
                                }
                            }
                            .listRowBackground(theme.cardBackground)
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .pnListHeaderBand(overlapsCard: false, inlineTitle: true)
        .pnScreen()
        .pnBackControl()
        .navigationTitle(s.weekTitle)
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// One nutrient over 7, 30 or 90 days, with the target line, which steps where the profile changed.
struct TrendsView: View {
    @Environment(\.pnTheme) private var theme
    let day: String
    let reader: TargetsReader

    @State private var key = "energyKcal"
    @State private var range = 7

    var body: some View {
        let s = Strings.active
        let points = reader.trend(for: key, days: range, ending: day)
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Picker(s.trendsTitle, selection: $key) {
                    ForEach(NutrientTotals.keys, id: \.self) { Text(s.nutrientName($0)).tag($0) }
                }
                .pickerStyle(.menu)
                Picker(s.trendsTitle, selection: $range) {
                    ForEach([7, 30, 90], id: \.self) { Text(s.trendsRange($0)).tag($0) }
                }
                .pickerStyle(.segmented)
                Chart {
                    ForEach(points) { point in
                        if let total = point.total {
                            BarMark(x: .value("day", point.date, unit: .day), y: .value(s.trendsTotal, total))
                                .foregroundStyle(PnColor.brandLeaf.opacity(0.75))
                        }
                    }
                    ForEach(points) { point in
                        if let target = point.target {
                            LineMark(x: .value("day", point.date, unit: .day), y: .value(s.trendsTarget, target))
                                .interpolationMethod(.stepCenter)
                                .foregroundStyle(theme.foregroundSoft)
                                .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                        }
                    }
                }
                .frame(height: 240)
                .padding(12)
                .pnCard()
            }
            .padding(20)
            .pnHeaderBand(overlapsCard: false)
        }
        .pnScreen()
        .pnBackControl()
        .navigationTitle(s.trendsTitle)
        .navigationBarTitleDisplayMode(.inline)
    }
}
