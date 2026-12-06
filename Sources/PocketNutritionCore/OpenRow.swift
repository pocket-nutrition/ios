// SPDX-License-Identifier: MPL-2.0

import Foundation

/// Which food row of the meal builder is open: at most one, by row id, or `nil` when all are closed.
///
/// The builder keeps only this id; the rows keep their own values, so closing a row (its "OK", its
/// header, or opening another row) never touches what was set in it. Android's `OpenRow` is the same
/// three rules, tested with the same cases.
public enum OpenRow {
    /// A tap on a row's header: opens it, closing whichever row was open, or closes it if it was the
    /// open one.
    public static func toggle(_ current: String?, tapped id: String) -> String? {
        current == id ? nil : id
    }

    /// The open row's "OK": every row is closed.
    public static func confirm(_ current: String?) -> String? {
        nil
    }

    /// A row was removed from the meal. If it was the open one, nothing is open any more; an id no row
    /// carries would otherwise read as "a row is open" for good.
    public static func remove(_ current: String?, removed id: String) -> String? {
        current == id ? nil : current
    }
}
