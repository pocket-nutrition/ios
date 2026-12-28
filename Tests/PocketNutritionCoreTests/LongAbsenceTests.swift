// SPDX-License-Identifier: MPL-2.0

import Foundation
import Testing
@testable import PocketNutritionCore

// Left mid-meal and reopened hours later, the app comes back on Aujourd'hui. Android asserts the same cases
// (`LongAbsenceTest`).
struct LongAbsenceTests {

    private let leftAt = Date(timeIntervalSince1970: 1_766_430_000)

    @Test func fiveHoursAwayOnTodayOrJournalReturnsToToday() {
        let now = leftAt.addingTimeInterval(longAbsenceSeconds)
        #expect(returnsToToday(leftAt: leftAt, now: now, tab: .today))
        #expect(returnsToToday(leftAt: leftAt, now: now, tab: .journal))
    }

    @Test func aShorterAbsenceKeepsTheScreen() {
        let now = leftAt.addingTimeInterval(longAbsenceSeconds - 1)
        #expect(!returnsToToday(leftAt: leftAt, now: now, tab: .today))
    }

    @Test func dishesAndSettingsStayAsLeft() {
        let now = leftAt.addingTimeInterval(2 * longAbsenceSeconds)
        #expect(!returnsToToday(leftAt: leftAt, now: now, tab: .dishes))
        #expect(!returnsToToday(leftAt: leftAt, now: now, tab: .settings))
    }

    @Test func neverLeftNeverReturns() {
        #expect(!returnsToToday(leftAt: nil, now: leftAt, tab: .today))
    }
}
