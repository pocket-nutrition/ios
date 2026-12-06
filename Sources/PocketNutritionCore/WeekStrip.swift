// SPDX-License-Identifier: MPL-2.0

import Foundation

// The Journal's week strip (meal-logging topic 2): seven days, Monday first, on a strict seven-column grid.
// Pure so Linux CI covers which days it shows, which one is selected, which ones are dimmed and which ones
// carry a dot. Android implements the same rules (`model/WeekStrip.kt`) and asserts the same cases.

public struct WeekStripDay: Equatable, Sendable {
    /// Start of the day, in the calendar's time zone.
    public let date: Date
    public let dayOfMonth: Int
    public let isSelected: Bool
    public let isToday: Bool
    /// After today: dimmed and not selectable.
    public let isFuture: Bool
    /// At least one meal saved that day: a dot under the number.
    public let isLogged: Bool
}

/// The Monday-to-Sunday week holding `selected`, in both languages (one grid for both apps).
/// `loggedDays` holds the start of each day with a saved meal.
public func weekStrip(
    selected: Date, today: Date, loggedDays: Set<Date>, calendar: Calendar = .current
) -> [WeekStripDay] {
    let selectedDay = calendar.startOfDay(for: selected)
    let todayStart = calendar.startOfDay(for: today)
    // Calendar weekday: 1 is Sunday, 2 Monday… so Monday is 0 days back and Sunday 6.
    let back = (calendar.component(.weekday, from: selectedDay) + 5) % 7
    let monday = calendar.date(byAdding: .day, value: -back, to: selectedDay) ?? selectedDay
    return (0..<7).map { offset in
        let date = calendar.startOfDay(for: calendar.date(byAdding: .day, value: offset, to: monday) ?? monday)
        return WeekStripDay(
            date: date,
            dayOfMonth: calendar.component(.day, from: date),
            isSelected: date == selectedDay,
            isToday: date == todayStart,
            isFuture: date > todayStart,
            isLogged: loggedDays.contains(date))
    }
}

/// The start of each day holding at least one of `dates`.
public func loggedDays(_ dates: [Date], calendar: Calendar = .current) -> Set<Date> {
    Set(dates.map { calendar.startOfDay(for: $0) })
}
