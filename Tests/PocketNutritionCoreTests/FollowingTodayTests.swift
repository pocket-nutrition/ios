// SPDX-License-Identifier: MPL-2.0

import Foundation
import Testing
@testable import PocketNutritionCore

// The app left open on today and reopened the next day must show the new today.
// Android asserts the same cases (`FollowingTodayTest`).
struct FollowingTodayTests {

    private let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Paris")!
        return c
    }()

    private func at(_ day: Int, _ hour: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour))!
    }

    @Test func aScreenOnTodayFollowsToTheNewToday() {
        let shown = followingToday(selected: at(17, 21), previousToday: at(17, 9), now: at(18, 8), calendar: calendar)
        #expect(calendar.isDate(shown, inSameDayAs: at(18, 0)))
    }

    @Test func aDayPickedByHandStaysPut() {
        let shown = followingToday(selected: at(12, 12), previousToday: at(17, 9), now: at(18, 8), calendar: calendar)
        #expect(calendar.isDate(shown, inSameDayAs: at(12, 0)))
    }

    @Test func nothingMovesWithinTheSameDay() {
        let selected = at(17, 7)
        let shown = followingToday(selected: selected, previousToday: at(17, 7), now: at(17, 23), calendar: calendar)
        #expect(shown == selected)
    }
}
