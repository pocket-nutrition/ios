// SPDX-License-Identifier: MPL-2.0

import Foundation
import Testing

import PocketNutritionCore

/// The Journal's week strip. Android's `WeekStripTest` asserts the same cases.
@Suite("week strip")
struct WeekStripTests {

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Paris")!
        return calendar
    }

    private func day(_ y: Int, _ m: Int, _ d: Int, hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: hour))!
    }

    private func start(_ y: Int, _ m: Int, _ d: Int) -> Date { calendar.startOfDay(for: day(y, m, d)) }

    @Test("the mockups' week: Monday 30 November to Sunday 6 December, Wednesday 2 selected and today")
    func referenceWeek() {
        let logged = loggedDays([day(2026, 11, 30, hour: 8), day(2026, 12, 1, hour: 13), day(2026, 12, 2, hour: 9)], calendar: calendar)
        let strip = weekStrip(selected: day(2026, 12, 2), today: day(2026, 12, 2, hour: 21), loggedDays: logged, calendar: calendar)
        #expect(strip.map(\.dayOfMonth) == [30, 1, 2, 3, 4, 5, 6])
        #expect(strip.map(\.date) == [start(2026, 11, 30), start(2026, 12, 1), start(2026, 12, 2), start(2026, 12, 3),
                                      start(2026, 12, 4), start(2026, 12, 5), start(2026, 12, 6)])
        #expect(strip.map(\.isSelected) == [false, false, true, false, false, false, false])
        #expect(strip.map(\.isToday) == [false, false, true, false, false, false, false])
        #expect(strip.map(\.isFuture) == [false, false, false, true, true, true, true])
        #expect(strip.map(\.isLogged) == [true, true, true, false, false, false, false])
    }

    @Test("a Sunday belongs to the week that started the Monday before")
    func sundayIsLast() {
        let strip = weekStrip(selected: day(2026, 12, 6), today: day(2026, 12, 9), loggedDays: [], calendar: calendar)
        #expect(strip.first?.date == start(2026, 11, 30) && strip.last?.date == start(2026, 12, 6))
        #expect(strip.last?.isSelected == true && strip.allSatisfy { !$0.isFuture })
    }

    @Test("a Monday starts its own week")
    func mondayIsFirst() {
        let strip = weekStrip(selected: day(2026, 12, 7), today: day(2026, 12, 7), loggedDays: [], calendar: calendar)
        #expect(strip.map(\.dayOfMonth) == [7, 8, 9, 10, 11, 12, 13])
        #expect(strip.first?.isSelected == true && strip.first?.isToday == true)
    }

    @Test("the week of a clock change still has seven distinct days, each at midnight")
    func daylightSaving() {
        // Summer time ends on Sunday 25 October 2026 in Paris: that day lasts 25 hours.
        let strip = weekStrip(selected: day(2026, 10, 25), today: day(2026, 12, 2), loggedDays: [], calendar: calendar)
        #expect(strip.map(\.dayOfMonth) == [19, 20, 21, 22, 23, 24, 25])
        #expect(Set(strip.map(\.date)).count == 7)
        #expect(strip.allSatisfy { calendar.component(.hour, from: $0.date) == 0 })
    }

    @Test("a dot needs a meal that day: one late in the evening still marks its own day, not the next")
    func dots() {
        let logged = loggedDays([day(2026, 12, 1, hour: 23)], calendar: calendar)
        let strip = weekStrip(selected: day(2026, 12, 2), today: day(2026, 12, 2), loggedDays: logged, calendar: calendar)
        #expect(strip.map(\.isLogged) == [false, true, false, false, false, false, false])
    }
}
