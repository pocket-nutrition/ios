// SPDX-License-Identifier: MPL-2.0

import Foundation

/// How long the app must have stayed in the background before it comes back on Aujourd'hui.
public let longAbsenceSeconds: TimeInterval = 5 * 60 * 60

/// Whether the app, back in front, leaves the screen it was left on for Aujourd'hui's top. Left mid-meal on
/// Aujourd'hui or the Journal (a meal's page, the add screen, a sheet) and reopened hours later, often the next
/// day, the person landed on yesterday's dinner with no clue where they were. After `longAbsenceSeconds` in
/// the background, those two tabs give way to Aujourd'hui. Mes plats and Réglages stay as they were left: a
/// dish being composed there is not thrown away. Android applies the same rule (`model/LongAbsence.kt`).
public func returnsToToday(leftAt: Date?, now: Date, tab: AppTab) -> Bool {
    guard let leftAt, tab == .today || tab == .journal else { return false }
    return now.timeIntervalSince(leftAt) >= longAbsenceSeconds
}
