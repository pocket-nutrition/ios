// SPDX-License-Identifier: MPL-2.0

import SwiftUI
import PocketNutritionCore
import PocketNutritionStrings

// The pieces Aujourd'hui (`TodayView`) and the Journal (`JournalDayView`) share: one day's meals and
// captures, their slot and day sums, a slot's title line and its "+". Both screens print the same figures
// the same way, so they are built here once.

/// One calendar day of the journal: its meals (oldest first), its captures still being analysed, and the
/// `day-slot-totals` sums.
@MainActor
struct DayMeals {
    let meals: [SavedMeal]
    let captures: [RecognitionEntry]
    let sums: DaySums

    init(day: Date, journal: JournalStore, recognition: RecognitionEntryStore, calendar: Calendar = .current) {
        meals = journal.meals
            .filter { calendar.isDate($0.savedAt, inSameDayAs: day) }
            .sorted { $0.savedAt < $1.savedAt }
        captures = recognition.entries
            .filter { $0.filedDay(calendar: calendar) == localDay(day, calendar: calendar) }
            .sorted { $0.createdAt < $1.createdAt }
        // A food still waiting for its figures counts nothing yet: its slot shows no "0 kcal" for it.
        sums = daySums(meals.filter { !isAwaitingFigures($0.record) }.map(\.slotMeal))
        self.calendar = calendar
    }

    private let calendar: Calendar

    func meals(in slot: MealSlot) -> [SavedMeal] {
        meals.filter { $0.effectiveSlot == slot }
    }

    /// The day's meals as vault records, the shape Core's slot functions work on.
    var records: [MealRecordPayload] { meals.map(\.record) }

    /// The slot's foods as one list (`slotFoods`): meals oldest first, each meal's foods in order.
    func foods(in slot: MealSlot) -> [MealItem] {
        let items = Dictionary(meals.flatMap(\.items).map { ($0.recordId, $0) }, uniquingKeysWith: { first, _ in first })
        return slotFoods(records, slot: slot, calendar: calendar).compactMap { items[$0.item.id] }
    }

    /// A capture sits under the meal it was made for.
    func captures(in slot: MealSlot) -> [RecognitionEntry] {
        captures.filter { $0.filedSlot(calendar: calendar) == slot }
    }

    /// Whether the slot prints its P/G/L line (`showsMacros`): typed calorie figures and foods still awaiting
    /// theirs have no macros to show, never "P 0 g".
    func showsMacros(in slot: MealSlot) -> Bool {
        PocketNutritionCore.showsMacros(slotFoods(records, slot: slot, calendar: calendar))
    }

    /// The same rule for the day line, over every slot.
    var showsDayMacros: Bool { slotOrder.contains(where: showsMacros(in:)) }
}

extension SavedMeal {
    var slotMeal: SlotMeal {
        let totals = recordTotals(record)
        return SlotMeal(
            slot: effectiveSlot, energyKcal: totals.energyKcal, proteinG: totals.proteinG,
            carbohydratesG: totals.carbohydratesG, fatG: totals.fatG)
    }
}

extension Sums {
    /// "583 kcal", "≥ 583 kcal" when a food does not know its energy, "—" when none does.
    func kcalText(lang: String) -> String {
        formatKcal(energyKcal, lang: lang, minimum: minimum.contains("energyKcal"))
    }
}

/// "P 37 g · G ≥ 78 g · L —": whole grams, as every total prints its macros.
@MainActor
func macroSummaryText(protein: NutrientSum, carbs: NutrientSum, fat: NutrientSum, lang: String) -> String {
    func whole(_ sum: NutrientSum) -> String { formatWhole(sum.rounded, lang: lang, minimum: sum.minimum) }
    return Strings.active.journalDayMacroSummary(protein: whole(protein), carbs: whole(carbs), fat: whole(fat))
        // The template puts the unit after every figure: an unknown one has none.
        .replacingOccurrences(of: "\(unknownFigure)\u{00A0}g", with: unknownFigure)
}

/// "Mercredi 2 décembre": the platform's long date in the active language, capitalised as a line start.
func longDayDate(_ date: Date, lang: String) -> String {
    let formatter = DateFormatter()
    formatter.locale = .app(lang)
    formatter.setLocalizedDateFormatFromTemplate("EEEE d MMMM")
    let text = formatter.string(from: date)
    return text.prefix(1).uppercased() + text.dropFirst()
}

/// A slot's name and, once something is logged, its kcal: the first line of a slot on both screens.
struct SlotTitleLine: View {
    @Environment(\.pnTheme) private var theme
    let slot: MealSlot
    let sums: Sums

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(Strings.active.mealSlotName(slot))
                .font(.headline)
                .foregroundStyle(theme.foreground)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            if sums.meals > 0 {
                Text(figures: sums.kcalText(lang: LanguageSettings.shared.effective))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(theme.foreground)
                    .monospacedDigit()
            }
        }
    }
}

/// A slot's "+" (`mealSlots.addTo`): a filled circle in a 44 pt target.
struct SlotAddButton: View {
    @Environment(\.pnTheme) private var theme
    let slot: MealSlot
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "plus")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(theme.actionForeground)
                .frame(width: 30, height: 30)
                .background(Circle().fill(theme.actionBackground))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Strings.active.mealSlotAddTo(slot))
    }
}

/// A dictation or photo under its slot: the outlined capture row. Deleting it is iOS's usual way, a swipe
/// to the left that uncovers "Supprimer", or the row's VoiceOver action; both ask first, with Android's
/// words (Android keeps its inline "Supprimer").
struct SlotCaptureRow: View {
    @Environment(\.pnTheme) private var theme
    let entry: RecognitionEntry
    let open: () -> Void
    @Environment(RecognitionCoordinator.self) private var recognition

    /// How far the row is pushed left: 0 at rest, `-deleteWidth` with "Supprimer" uncovered.
    @State private var offset: CGFloat = 0
    /// Where the row settled after the last swipe, which the next drag starts from.
    @State private var restingOffset: CGFloat = 0
    @State private var isConfirmingDelete = false

    private static let deleteWidth: CGFloat = 96
    private static let cornerRadius: CGFloat = 14

    var body: some View {
        let s = Strings.active
        Button {
            if offset < 0 { settle(open: false) } else { open() }
        } label: {
            JournalCaptureRow(entry: entry, isOffline: recognition.isOffline)
                .padding(.horizontal, 14)
                .padding(.vertical, 4)
                .pnPendingCard(cornerRadius: Self.cornerRadius)
        }
        .buttonStyle(.plain)
        .offset(x: offset)
        .accessibilityAction(named: Text(s.journalDelete)) { isConfirmingDelete = true }
        // Behind the row, at its height: uncovered as the row slides left.
        .background(alignment: .trailing) {
            if offset < 0 { deleteButton(s) }
        }
        // Only a mostly horizontal drag moves the row: the page still scrolls.
        .onHorizontalSwipe(changed: dragged, ended: { released($0, velocity: $1) })
        .confirmationDialog(
            s.voiceDeleteTitle, isPresented: $isConfirmingDelete, titleVisibility: .visible
        ) {
            Button(s.voiceDeleteConfirm, role: .destructive) { recognition.delete(entry.localId) }
            Button(s.slotMenuCancel, role: .cancel) { settle(open: false) }
        } message: {
            Text(s.voiceDeleteBody(hasAudio: entry.audioFile != nil, ready: entry.state == .ready))
        }
    }

    private func deleteButton(_ s: AppTexts) -> some View {
        Button {
            isConfirmingDelete = true
        } label: {
            Text(s.journalDelete)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(theme.inverseForeground)
                .frame(width: Self.deleteWidth - 8)
                .frame(maxHeight: .infinity)
                .background(PnColor.statusBad, in: RoundedRectangle(cornerRadius: Self.cornerRadius, style: .continuous))
        }
        .buttonStyle(.plain)
        // The row's own VoiceOver action does the same: the uncovered button is not a second stop.
        .accessibilityHidden(true)
    }

    private func dragged(_ dx: CGFloat) {
        offset = min(0, max(-Self.deleteWidth * 1.5, restingOffset + dx))
    }

    /// Opens past half the button's width, or on a quick flick to the left; closes otherwise.
    private func released(_ dx: CGFloat, velocity: CGFloat) {
        settle(open: restingOffset + dx + velocity * 0.1 < -Self.deleteWidth / 2)
    }

    private func settle(open isOpen: Bool) {
        restingOffset = isOpen ? -Self.deleteWidth : 0
        withAnimation(.snappy(duration: 0.25)) { offset = restingOffset }
    }
}
