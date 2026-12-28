// SPDX-License-Identifier: MPL-2.0

import Foundation

/// The day a day-scoped screen shows once the calendar has moved on. A screen that showed
/// the day that was today (`previousToday`) follows to the new today (`now`); a day the person picked by
/// hand stays as they left it. The app stays in memory in the background, so without this a screen opened
/// yesterday still shows yesterday the next morning. Android applies the same rule (`model/FollowingToday.kt`).
public func followingToday(
    selected: Date, previousToday: Date, now: Date, calendar: Calendar = .current
) -> Date {
    guard !calendar.isDate(now, inSameDayAs: previousToday) else { return selected }
    return calendar.isDate(selected, inSameDayAs: previousToday) ? now : selected
}
