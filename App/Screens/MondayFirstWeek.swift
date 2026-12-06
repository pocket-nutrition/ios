// SPDX-License-Identifier: MPL-2.0

import SwiftUI

extension View {
    /// A date picker whose weeks start on Monday, as the Journal's week strip does in both languages. Left to
    /// itself the picker follows its locale, and en_US (like the device's own, in the US) starts on Sunday.
    /// `locale` keeps its language and formats; only the first day of the week changes.
    func mondayFirstWeek(locale: Locale = .current) -> some View {
        var components = Locale.Components(locale: locale)
        components.firstDayOfWeek = .monday
        var calendar = Calendar.current
        calendar.locale = Locale(components: components)
        calendar.firstWeekday = 2
        return environment(\.locale, Locale(components: components)).environment(\.calendar, calendar)
    }
}
