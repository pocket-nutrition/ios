// SPDX-License-Identifier: MPL-2.0

import Testing

import PocketNutritionStrings

@Suite("Paths named in a text")
struct SettingsPathTests {

    /// The refusal of the recognition server ends on the way to its setting: a renamed screen must not leave the
    /// path pointing at nothing. A no-break space before each ›, so the path never breaks before one.
    @Test("the closed message ends on the labels of the real screens", arguments: ["fr", "en"])
    func closedMessage(lang: String) {
        let t = AppTexts(language: lang)
        let path = [t.tabsSettings, t.serversTitle, t.serversRecognitionTitle].joined(separator: "\u{00A0}› ")
        #expect(t.recognitionClosedBody.hasSuffix(path + "."))
    }
}
