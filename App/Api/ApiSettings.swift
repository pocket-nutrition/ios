// SPDX-License-Identifier: MPL-2.0

import Foundation
import PocketNutritionCore

/// Lets a contributor point the app at their own backend instead of the official API.
///
/// Persisted in `UserDefaults` rather than Keychain: the override is a plain URL, not a secret, and
/// there is no reason it should survive past a reinstall. An absent or blank value means "use the
/// official server" — that is what lets `SettingsView`'s "back to official" action work by clearing the
/// key rather than by having to know `PocketNutritionApi.defaultBaseURL`'s literal value.
enum ApiSettings {

    private static let defaultsKey = "customApiBaseURL"

    /// The raw text the user saved, or `nil` if no override is set — regardless of whether that text
    /// still parses as a valid URL. `SettingsView` uses this, not `baseURL`, to prefill the text field:
    /// showing back exactly what was typed, even if it has since become invalid, is what lets a typo
    /// be corrected instead of silently discarded.
    static var customRawValue: String? {
        UserDefaults.standard.string(forKey: defaultsKey)
    }

    /// What `PocketNutritionApi` actually sends every request to: the saved override when one is set
    /// and still valid, otherwise `PocketNutritionApi.defaultBaseURL`. Computed rather than cached —
    /// a change made from `SettingsView` must take effect on the very next request, not after the app is
    /// relaunched.
    static var baseURL: URL {
        guard let raw = customRawValue, let url = nutritionServerURL(raw) else {
            return PocketNutritionApi.defaultBaseURL
        }
        return url
    }

    /// Validates `raw` (`nutritionServerURL`: https with a host) and, if it passes, saves it as the
    /// override. Returns `false` without touching storage otherwise. A saved `http://` override from an
    /// older version is ignored by `baseURL`, which then uses the official server.
    ///
    /// A blank string is treated as "reset", since that is what an emptied text field means.
    @discardableResult
    static func setCustomBaseURL(_ raw: String) -> Bool {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            reset()
            return true
        }
        guard nutritionServerURL(trimmed) != nil else { return false }
        UserDefaults.standard.set(trimmed, forKey: defaultsKey)
        return true
    }

    /// Restores the official server.
    static func reset() {
        UserDefaults.standard.removeObject(forKey: defaultsKey)
    }
}
