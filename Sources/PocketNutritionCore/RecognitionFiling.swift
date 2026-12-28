// SPDX-License-Identifier: MPL-2.0

import Foundation

// Where a capture belongs in the journal, and which of its foods still wait for the person.

/// The meal and the day an add screen is open on, which its captures keep.
public struct CaptureMeal: Equatable, Sendable {
    public let slot: MealSlot
    /// "YYYY-MM-DD".
    public let day: String

    public init(slot: MealSlot, day: String) {
        self.slot = slot
        self.day = day
    }
}

extension RecognitionEntry {

    /// The meal and day it is filed under.
    public func filedMeal(calendar: Calendar = .current) -> CaptureMeal {
        CaptureMeal(slot: filedSlot(calendar: calendar), day: filedDay(calendar: calendar))
    }

    /// The meal it was dictated or photographed for. A capture kept from before that was stored goes by the time
    /// it was made.
    public func filedSlot(calendar: Calendar = .current) -> MealSlot {
        slot.flatMap(MealSlot.init(rawValue:))
            ?? mealSlot(for: Date(timeIntervalSince1970: createdAt), calendar: calendar)
    }

    /// The calendar day it was made for, "YYYY-MM-DD"; the day it was made when not stored.
    public func filedDay(calendar: Calendar = .current) -> String {
        day ?? localDay(Date(timeIntervalSince1970: createdAt), calendar: calendar)
    }

    /// When a food of this capture is dated in its meal: the capture's own time when that falls in the meal it is
    /// filed under; nil otherwise, for the usual rule of logging into another meal (`slotTime`).
    public func mealDate(calendar: Calendar = .current) -> Date? {
        let made = Date(timeIntervalSince1970: createdAt)
        guard localDay(made, calendar: calendar) == filedDay(calendar: calendar),
              mealSlot(for: made, calendar: calendar) == filedSlot(calendar: calendar)
        else { return nil }
        return made
    }

    /// The foods neither added nor ignored yet, by their position in the result.
    public var openItems: [Int] {
        let handled = Set(handledItems ?? [])
        return (result?.items ?? []).indices.filter { !handled.contains($0) }
    }

    /// The entry once the food at `index` was added or ignored. The capture is deleted when none is left.
    public func handlingItem(_ index: Int) -> RecognitionEntry {
        guard openItems.contains(index) else { return self }
        var next = self
        next.handledItems = (handledItems ?? []) + [index]
        return next
    }
}

/// The first moment of a stored day ("YYYY-MM-DD") in the calendar's time zone; nil for anything else.
public func startOfLocalDay(_ day: String, calendar: Calendar = .current) -> Date? {
    let parts = day.split(separator: "-").compactMap { Int($0) }
    guard parts.count == 3 else { return nil }
    return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
}
