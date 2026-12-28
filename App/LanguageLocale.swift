// SPDX-License-Identifier: MPL-2.0

import Foundation

extension Locale {
    /// The locale that writes dates and times in a language of the app: the app's language, not the phone's.
    /// English and French keep the region their formats were designed with, "7:30 PM" and "19:30".
    static func app(_ language: String) -> Locale {
        switch language {
        case "en": Locale(identifier: "en_US")
        case "fr": Locale(identifier: "fr_FR")
        default: Locale(identifier: language)
        }
    }

    @MainActor
    static var app: Locale { app(LanguageSettings.shared.effective) }
}
