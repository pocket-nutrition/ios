// SPDX-License-Identifier: MPL-2.0

import Foundation

/// The four tabs of the app, in the order the tab bar shows them (design: meal-logging topic 5).
///
/// Android's `AppTab` is the same four tabs with the same rules, tested with the same cases; its last tab
/// reads "Paramètres" where this one reads "Réglages" (contract `tabs.settings`, `platforms.android`).
public enum AppTab: String, CaseIterable, Sendable {
    case today
    case journal
    case dishes
    case settings

    /// The tab the app opens on.
    public static let home: AppTab = .today

    /// Aujourd'hui and Journal carry the add action ("+" in the navigation bar here, an extended FAB on
    /// Android). Mes plats will get its own "Nouveau plat"; Réglages has none.
    public var hasAddMealAction: Bool {
        self == .today || self == .journal
    }

    /// The slot the add action opens today's meal builder on: the one of the current time, changeable in
    /// the builder. `nil` on a tab without the action.
    public func addMealSlot(at date: Date, calendar: Calendar = .current) -> MealSlot? {
        hasAddMealAction ? mealSlot(for: date, calendar: calendar) : nil
    }
}
