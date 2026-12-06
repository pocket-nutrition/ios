// SPDX-License-Identifier: MPL-2.0

import Foundation
import Testing

import PocketNutritionCore

/// The tab shell: four tabs in a fixed order, and the add action on the two meal tabs only, opening on
/// the slot of the current time. Android's `AppTabTest` runs the same cases.
@Suite("app tabs")
struct AppTabTests {

    private var paris: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Paris")!
        return calendar
    }

    private func at(_ hour: Int, _ minute: Int) -> Date {
        paris.date(from: DateComponents(year: 2026, month: 12, day: 2, hour: hour, minute: minute))!
    }

    @Test("four tabs, Aujourd'hui first, then Journal, Mes plats and Réglages")
    func order() {
        #expect(AppTab.allCases == [.today, .journal, .dishes, .settings])
        #expect(AppTab.home == .today)
    }

    @Test("the add action is on Aujourd'hui and Journal only")
    func addActionTabs() {
        #expect(AppTab.allCases.filter(\.hasAddMealAction) == [.today, .journal])
    }

    @Test("the add action opens on the slot of the current time")
    func addSlotByTime() {
        #expect(AppTab.today.addMealSlot(at: at(8, 0), calendar: paris) == .breakfast)
        #expect(AppTab.journal.addMealSlot(at: at(13, 0), calendar: paris) == .lunch)
        #expect(AppTab.today.addMealSlot(at: at(16, 30), calendar: paris) == .snack)
        #expect(AppTab.journal.addMealSlot(at: at(19, 30), calendar: paris) == .dinner)
    }

    @Test("Mes plats and Réglages have no add action")
    func noAddSlot() {
        #expect(AppTab.dishes.addMealSlot(at: at(13, 0), calendar: paris) == nil)
        #expect(AppTab.settings.addMealSlot(at: at(13, 0), calendar: paris) == nil)
    }
}
