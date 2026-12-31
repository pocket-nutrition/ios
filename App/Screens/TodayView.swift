// SPDX-License-Identifier: MPL-2.0

import SwiftUI
import PocketNutritionCore

/// The Aujourd'hui tab's content (meal-logging topic 1d, decision 14): under the bar's title, the date, one line with the
/// day's key figure, the four slots, then "Bilan du jour".
///
/// Each slot is the Journal's slot (`SlotSection`): header, P/G/L, one row per food. An empty slot
/// whose same slot held foods yesterday offers "J'ai mangé la même chose qu'hier" (part B), here only: never on
/// a past day. "Définir mes objectifs" and "Noter mon poids" live in Réglages → Objectifs quotidiens. No meal
/// time is shown (decision 13).
///
/// `JournalView` owns the sheets, the builder and the food editor; this view reports taps through its closures.
struct TodayView<Header: View, Footer: View>: View {
    @Environment(\.pnTheme) private var theme

    /// A slot's "+": its page, with the add screen over it.
    let add: (MealSlot) -> Void
    /// A slot's header (nil) or one of its foods: the meal's page, selected on that food.
    let open: (MealSlot, MealItem?) -> Void
    let deleteFood: (MealItem) -> Void
    let saveDish: ([MealItem]) -> Void
    /// "J'ai mangé la même chose qu'hier": yesterday's meals of the slot, to copy into today's.
    let copyYesterday: ([MealRecordPayload], MealSlot) -> Void
    let openCapture: (RecognitionEntry) -> Void
    /// The card, or its "Voir les N autres": Détail du jour for "YYYY-MM-DD".
    let openDayDetail: (String) -> Void
    /// Above the slots: the storage banner.
    @ViewBuilder let header: () -> Header
    /// In place of "Bilan du jour" while the journal is empty: the four ways to log and the privacy line.
    @ViewBuilder let firstLaunch: () -> Footer

    @Environment(JournalStore.self) private var store
    @Environment(RecognitionEntryStore.self) private var recognitionStore
    @Environment(TargetsStore.self) private var targets
    @Environment(ReferenceIntakesStore.self) private var reference
    @Environment(NutrientsShownStore.self) private var nutrientsShown
    /// The day shown: moves on when the calendar does, even if the app stayed open or in memory.
    @Environment(CurrentDay.self) private var currentDay
    @AppStorage(TargetsFeature.defaultsKey) private var isTargetsEnabled = TargetsFeature.defaultEnabled
    @Environment(\.pnHeader) private var pageHeader

    private var lang: String { LanguageSettings.shared.effective }

    /// The content's side padding, which the header's band reaches across.
    private static var sidePadding: CGFloat { 16 }

    var body: some View {
        let now = currentDay.now
        let day = DayMeals(day: now, journal: store, recognition: recognitionStore)
        let yesterday = DayMeals(
            day: Calendar.current.date(byAdding: .day, value: -1, to: now) ?? now, journal: store,
            recognition: recognitionStore)
        let card = cardModel(day: day, on: localDay(now))
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                titleBlock(now, card: card)
                header()
                sectionLabel(Strings.active.todayMealsHeader)
                slots(day, yesterday: yesterday)
                if store.meals.isEmpty && recognitionStore.entries.isEmpty {
                    firstLaunch().padding(.top, 20)
                } else {
                    sectionLabel(Strings.active.todaySummaryHeader).padding(.top, 10)
                    DayCardView(model: card) { openDayDetail(localDay(now)) }
                    if isTargetsEnabled && targetsOutcome(on: localDay(now)) == .needsTable {
                        Text(Strings.active.targetsNeedConnection)
                            .font(.caption).foregroundStyle(theme.foregroundSoft).padding(.top, 8)
                    }
                }
            }
            .padding(.horizontal, Self.sidePadding)
            .padding(.bottom, 24)
            .pnHeaderBand(overlapsCard: false)
        }
        .task { if isTargetsEnabled { await reference.refreshIfStale() } }
    }

    // MARK: - Title and key figure

    private func titleBlock(_ now: Date, card: DayCardModel) -> some View {
        // The title itself is the navigation bar's large title (serif, see NavigationBarStyle), so it
        // turns into the bar's small title on scroll instead of sliding under the status bar. The date and
        // the key figure are still the header: the band continues behind them.
        VStack(alignment: .leading, spacing: 4) {
            Text(longDayDate(now, lang: lang))
                .font(.subheadline)
                .foregroundStyle(pageHeader.foregroundSoft)
            keyFigure(card).padding(.top, 4)
        }
        .padding(.bottom, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .pnHeaderBlock(bleed: Self.sidePadding, below: 6)
    }

    /// "885 kcal restantes · 1 215 / 2 100" with a small ring (targets on), "1 215 kcal aujourd'hui" without:
    /// the figure in serif, the words in sans, what follows the "·" softer.
    private func keyFigure(_ card: DayCardModel) -> some View {
        let s = Strings.active
        let figure = card.figure
        let kcal = card.kcalText
        let consumed = card.consumedText
        let target = formatGroupedNumber(Double(figure.targetKcal ?? 0), lang: lang)
        let full = switch figure.kind {
        case .remaining: s.todayHeaderRemaining(kcal: kcal, consumed: consumed, target: target)
        case .beyond: s.todayHeaderBeyond(kcal: kcal, consumed: consumed, target: target)
        case .consumed: s.todayHeaderConsumed(kcal)
        }
        // The figure stands wherever the language puts it; the part after " · " is the consumed / target reminder.
        let place = full.range(of: kcal)
        let lead = place.map { String(full[..<$0.lowerBound]) } ?? ""
        let rest = place.map { String(full[$0.upperBound...]) } ?? " " + full
        let split = rest.range(of: " · ")
        let words = split.map { String(rest[..<$0.lowerBound]) } ?? rest
        let tail = split.map { String(rest[$0.lowerBound...]) } ?? ""
        return HStack(alignment: .center, spacing: 8) {
            if let fraction = figure.ringFraction {
                KcalRing(fraction: fraction, lineWidth: 2.5).frame(width: 18, height: 18)
            }
            (Text(figures: lead).font(.body.weight(.medium)).foregroundStyle(pageHeader.foreground)
                + Text(figures: kcal).font(.system(.title3, design: .serif)).foregroundStyle(pageHeader.foreground)
                + Text(figures: words).font(.body.weight(.medium)).foregroundStyle(pageHeader.foreground)
                + Text(figures: tail).font(.subheadline).foregroundStyle(pageHeader.foregroundSoft))
                .monospacedDigit()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(full)
        .accessibilityIdentifier("today-key-figure")
    }

    private func sectionLabel(_ text: String) -> some View {
        Text(text.uppercased())
            .font(.caption2.weight(.semibold))
            .tracking(0.6)
            .foregroundStyle(theme.foregroundSoft)
            .padding(.horizontal, 4)
            .padding(.top, 14)
            .padding(.bottom, 8)
            .accessibilityAddTraits(.isHeader)
    }

    // MARK: - Slots

    /// The four slots, each the Journal's slot with its foods, and any capture under its slot.
    private func slots(_ day: DayMeals, yesterday: DayMeals) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(day.sums.slots, id: \.slot) { slotSums in
                let slot = slotSums.slot
                let captures = day.captures(in: slot)
                SlotSection(
                    slotSums: slotSums, foods: day.foods(in: slot), showsMacros: day.showsMacros(in: slot), captures: captures,
                    yesterdayOffers: captures.isEmpty ? yesterdayOffers(slot, today: day, yesterday: yesterday) : [],
                    actions: SlotActions(
                        add: { add(slot) }, openCapture: openCapture, open: { open(slot, $0) }, deleteFood: deleteFood,
                        saveDish: saveDish, deleteSlot: { day.meals(in: slot).forEach(store.delete) }))
            }
        }
        .padding(.top, -14)
    }

    /// What `slot` offers to copy from yesterday while today's is empty (`sameAsYesterday`): one line
    /// per source slot, "Flocons d'avoine · Banane · 289 kcal" under its title.
    private func yesterdayOffers(_ slot: MealSlot, today: DayMeals, yesterday: DayMeals) -> [YesterdayOfferLine] {
        sameAsYesterday(today: today.records, yesterday: yesterday.records, slot: slot).map { offer in
            let foods = offer.meals.flatMap(\.items).map(\.label).joined(separator: " · ")
            let kcal = energySum(over: offer.meals)
            return YesterdayOfferLine(
                source: offer.source, title: Strings.active.slotFoodYesterdayOffer(offer),
                summary: "\(foods) · \(formatKcal(kcal.rounded, lang: lang, minimum: kcal.minimum))"
            ) { copyYesterday(offer.meals, slot) }
        }
    }

    // MARK: - Card

    private func targetsOutcome(on day: String) -> DayTargetsOutcome {
        TargetsReader(journal: store, targets: targets, reference: reference).outcome(on: day)
    }

    /// The nutrients are Nutriments affichés (the watch list with targets on, the own list off); the day's
    /// targets, for the ring and the bars, only once they are in force.
    private func cardModel(day: DayMeals, on dayKey: String) -> DayCardModel {
        let outcome = isTargetsEnabled ? targetsOutcome(on: dayKey) : .none
        let isOn = outcome != .none && outcome != .needsTable
        return DayCardModel(
            meals: day.meals,
            targets: isOn ? outcome.targets : nil,
            chosen: nutrientsShown.chosen(targets: targets, isTargetsEnabled: isTargetsEnabled),
            lang: lang, s: Strings.active)
    }
}
