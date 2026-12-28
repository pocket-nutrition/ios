// SPDX-License-Identifier: MPL-2.0

import PocketNutritionCore
import PocketNutritionMessages
import PocketNutritionStrings

/// The app's texts, in whichever language is active.
///
/// Every text lives in the copy deck of the contracts repository, one ICU file per language, and
/// `contract/swift-strings` turns each key into a member of `AppTexts`: `journal.empty` is
/// `Strings.active.journalEmpty`. To add or reword one, change the deck, never this app: nothing here holds a
/// word of its own. Texts that depend on a case of the app's own types are in `AppTexts+Domain.swift`.
enum Strings {
    /// Read again on every use, never cached, so a screen follows a change of language at once.
    @MainActor
    static var active: AppTexts {
        AppTexts(language: LanguageSettings.shared.effective)
    }
}
