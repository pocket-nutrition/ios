// SPDX-License-Identifier: MPL-2.0

import SwiftUI
import PocketNutritionCore

/// The Journal tab's content (meal-logging topic 2): one day at a time, picked from a week strip, then the
/// day's figures and its four slots, each with its foods.
///
/// The figures follow the `day-slot-totals` rule (each rounded once from its own sum) and print through
/// `formatGroupedNumber`. No time is shown (decision 13): a meal's time stays stored, for order and the
/// vault record. Each slot is `SlotSection`, the same as on Aujourd'hui: a food moves to
/// another slot from its own sheet.
///
/// `JournalView` owns the sheets and the builder; this view reports taps through its closures.
struct JournalDayView<Header: View, Footer: View>: View {
    @Environment(\.pnTheme) private var theme

    @Binding var selectedDay: Date
    /// A slot's "+", for the selected day.
    let add: (MealSlot, Date) -> Void
    /// A slot's header (nil) or one of its foods: the meal's page on that day, selected on that food.
    let open: (MealSlot, Date, MealItem?) -> Void
    let deleteFood: (MealItem) -> Void
    let openCapture: (RecognitionEntry) -> Void
    /// The slot menu's "Enregistrer comme plat", with every food of the slot.
    let saveDish: ([MealItem]) -> Void
    let openDayDetail: (String) -> Void
    @ViewBuilder let header: () -> Header
    @ViewBuilder let footer: () -> Footer

    @Environment(JournalStore.self) private var store
    @Environment(RecognitionEntryStore.self) private var recognitionStore
    @Environment(TargetsStore.self) private var targets
    @Environment(ReferenceIntakesStore.self) private var reference
    @AppStorage(TargetsFeature.defaultsKey) private var isTargetsEnabled = TargetsFeature.defaultEnabled

    private var lang: String { LanguageSettings.shared.effective }
    private var calendar: Calendar { .current }

    var body: some View {
        let day = DayMeals(day: selectedDay, journal: store, recognition: recognitionStore, calendar: calendar)
        let sums = day.sums
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                WeekStripView(
                    days: weekStrip(
                        selected: selectedDay, today: Date(),
                        loggedDays: loggedDays(store.meals.map(\.savedAt))),
                    lang: lang
                ) { selectedDay = $0 }
                .padding(.bottom, 14)
                dayLine(sums.day, showsMacros: day.showsDayMacros)
                header()
                if isTargetsEnabled { targetsRow }
                ForEach(sums.slots, id: \.slot) { slotSums in
                    let slot = slotSums.slot
                    SlotSection(
                        slotSums: slotSums, foods: day.foods(in: slot), showsMacros: day.showsMacros(in: slot),
                        captures: day.captures(in: slot),
                        actions: SlotActions(
                            add: { add(slot, selectedDay) }, openCapture: openCapture, open: { open(slot, selectedDay, $0) },
                            deleteFood: deleteFood, saveDish: saveDish,
                            deleteSlot: { day.meals(in: slot).forEach(store.delete) }))
                }
                footer()
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
            .pnHeaderBand(overlapsCard: false)
        }
    }

    // MARK: - Day

    private func dayLine(_ day: Sums, showsMacros: Bool) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline) {
                Text(longDayDate(selectedDay, lang: lang))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(theme.foreground)
                Spacer(minLength: 8)
                if day.meals > 0 {
                    Text(figures: day.kcalText(lang: lang))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(theme.foreground)
                }
            }
            if day.meals > 0 && showsMacros {
                SlotMacroLine(sums: day)
            }
        }
        .accessibilityElement(children: .combine)
        .padding(.bottom, 10)
    }

    /// The day's watch-list rings when daily targets are on, tappable for the day detail, as the journal
    /// had them before the rework.
    @ViewBuilder
    private var targetsRow: some View {
        let reader = TargetsReader(journal: store, targets: targets, reference: reference)
        let day = localDay(selectedDay)
        let outcome = reader.outcome(on: day)
        if outcome == .needsTable {
            Text(Strings.active.targetsNeedConnection).font(.caption).foregroundStyle(theme.foregroundSoft)
                .padding(.bottom, 10)
        } else if outcome != .none {
            Button {
                openDayDetail(day)
            } label: {
                DayRingsRow(day: day, reader: reader, keys: targets.watchList.keys)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .pnCard()
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("day-rings-\(day)")
            .padding(.bottom, 10)
            .task { await reference.refreshIfStale() }
        }
    }
}

/// Seven days, Monday first, each centred in its own column: the letter, the number and the dot of a day
/// with meals. The selected day sits in a filled pill; days after today are dimmed and cannot be picked.
struct WeekStripView: View {
    @Environment(\.pnTheme) private var theme
    let days: [WeekStripDay]
    let lang: String
    let select: (Date) -> Void

    var body: some View {
        HStack(spacing: 0) {
            ForEach(days, id: \.date) { day in
                Button {
                    select(day.date)
                } label: {
                    column(day)
                }
                .buttonStyle(.plain)
                .disabled(day.isFuture)
                .frame(maxWidth: .infinity)
                .accessibilityLabel(label(day))
                .accessibilityAddTraits(day.isSelected ? .isSelected : [])
                .accessibilityIdentifier("week-day-\(day.dayOfMonth)")
            }
        }
    }

    private func column(_ day: WeekStripDay) -> some View {
        let foreground = day.isSelected ? theme.actionForeground : (day.isFuture ? theme.foregroundSoft.opacity(0.45) : theme.foreground)
        return VStack(spacing: 3) {
            Text(letter(day.date))
                .font(.caption2.weight(.semibold))
                .foregroundStyle(day.isSelected ? theme.actionForeground : theme.foregroundSoft.opacity(day.isFuture ? 0.45 : 1))
            Text("\(day.dayOfMonth)")
                .font(.body.weight(day.isSelected || day.isToday ? .bold : .regular))
                .foregroundStyle(foreground)
                .monospacedDigit()
            Circle()
                .fill(day.isSelected ? theme.actionForeground : PnColor.brandLeaf)
                .frame(width: 5, height: 5)
                .opacity(day.isLogged ? 1 : 0)
        }
        .frame(width: 40)
        .padding(.vertical, 7)
        .background(Capsule().fill(day.isSelected ? theme.actionBackground : Color.clear))
        .contentShape(Rectangle())
    }

    private func letter(_ date: Date) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = .app(lang)
        let weekday = Calendar.current.component(.weekday, from: date)
        return calendar.veryShortStandaloneWeekdaySymbols[weekday - 1]
    }

    private func label(_ day: WeekStripDay) -> String {
        let date = longDayDate(day.date, lang: lang)
        return day.isLogged ? Strings.active.journalDayLoggedDayA11y(date) : date
    }
}
