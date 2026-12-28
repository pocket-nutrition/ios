// SPDX-License-Identifier: MPL-2.0

import Foundation
import Observation

/// The calendar day the app is in, for the screens that show "today". A view that reads
/// `Date()` in its body is only drawn again when one of its inputs changes, and the app stays in memory in
/// the background: left on Aujourd'hui in the evening, it still showed that day the next morning. Screens
/// read `now` from here instead, and it changes when the day does, so they are drawn again then.
@MainActor
@Observable
final class CurrentDay {

    /// A moment of the current day; replaced only when the day changes, so the views redraw once a day.
    private(set) var now: Date

    init(now: Date = Date()) {
        self.now = now
    }

    /// Called when the app comes to the front and when the system reports a day or clock change.
    func refresh(_ date: Date = Date(), calendar: Calendar = .current) {
        guard !calendar.isDate(date, inSameDayAs: now) else { return }
        now = date
    }
}
