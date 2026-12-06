// SPDX-License-Identifier: MPL-2.0

import Foundation
import Testing

@testable import PocketNutritionCore

/// Same cases as Android's `JournalViewerTest`.
@Suite("journal viewer")
struct JournalViewerTests {

    @Test("an account on the official vault gets the official viewer")
    func official() {
        let expected = URL(string: "https://me.pocketnutrition.org")
        #expect(journalViewerURL(vaultServerURL: URL(string: "https://vault.pocketnutrition.org")!) == expected)
        #expect(journalViewerURL(vaultServerURL: URL(string: "https://Vault.PocketNutrition.org/")!) == expected)
        #expect(journalViewerURL(vaultServerURL: URL(string: "https://vault.pocketnutrition.org:443")!) == expected)
    }

    @Test("a self-hosted vault gets none: the official viewer cannot read it")
    func selfHosted() {
        #expect(journalViewerURL(vaultServerURL: URL(string: "https://vault.example.org")!) == nil)
        #expect(journalViewerURL(vaultServerURL: URL(string: "https://localhost:8443")!) == nil)
        #expect(journalViewerURL(vaultServerURL: URL(string: "https://vault.pocketnutrition.org.example.org")!) == nil)
        #expect(journalViewerURL(vaultServerURL: URL(string: "https://vault.pocketnutrition.org:8443")!) == nil)
        #expect(journalViewerURL(vaultServerURL: URL(string: "http://vault.pocketnutrition.org")!) == nil)
    }

    @Test("the screen writes the address without its scheme")
    func address() {
        #expect(journalViewerAddress(JournalViewer.officialURL) == "me.pocketnutrition.org")
    }

    @Test("the shared text is the message, then the full URL on its own line")
    func shareText() {
        #expect(
            journalViewerShareText(message: "Mon journal Pocket Nutrition, à ouvrir sur un ordinateur\u{00A0}:", viewer: JournalViewer.officialURL)
                == "Mon journal Pocket Nutrition, à ouvrir sur un ordinateur\u{00A0}:\nhttps://me.pocketnutrition.org"
        )
        #expect(
            journalViewerShareText(message: "My Pocket Nutrition journal, to open on a computer:", viewer: JournalViewer.officialURL)
                == "My Pocket Nutrition journal, to open on a computer:\nhttps://me.pocketnutrition.org"
        )
    }
}
