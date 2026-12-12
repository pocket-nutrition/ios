// SPDX-License-Identifier: MPL-2.0

import Foundation
import Testing

import PocketNutritionCore

/// The Servers screen's chips and the root card's summary: official or custom, the vault's state, and the
/// recognition row's lock. Android asserts the same cases.
@Suite("server settings status")
struct ServerSettingsStatusTests {

    private let official = URL(string: "https://api.pocketnutrition.org")!

    private func status(_ current: String) -> ServerAddressStatus {
        serverAddressStatus(current: URL(string: current)!, official: official)
    }

    @Test("the official address is official, written any way that means the same server")
    func officialAddress() {
        #expect(status("https://api.pocketnutrition.org") == .official)
        #expect(status("https://api.pocketnutrition.org/") == .official)
        #expect(status("HTTPS://API.PocketNutrition.org") == .official)
    }

    @Test("another host, port, path or scheme is custom")
    func customAddress() {
        #expect(status("https://reco.exemple.org") == .custom)
        #expect(status("https://api.pocketnutrition.org:8443") == .custom)
        #expect(status("https://api.pocketnutrition.org/v2") == .custom)
        #expect(status("http://api.pocketnutrition.org") == .custom)
    }

    @Test("the root card is official only while both addresses are")
    func summary() {
        #expect(serversSummaryStatus(nutrition: .official, recognition: .official) == .official)
        #expect(serversSummaryStatus(nutrition: .custom, recognition: .official) == .custom)
        #expect(serversSummaryStatus(nutrition: .official, recognition: .custom) == .custom)
        #expect(serversSummaryStatus(nutrition: .custom, recognition: .custom) == .custom)
    }

    @Test("the vault row: off without a session, on with one, locked behind Face ID")
    func vaultStates() {
        #expect(vaultRowStatus(isLinked: false, isScreenLocked: false) == .off)
        // A lock left over without a session is no session.
        #expect(vaultRowStatus(isLinked: false, isScreenLocked: true) == .off)
        #expect(vaultRowStatus(isLinked: true, isScreenLocked: false) == .on)
        #expect(vaultRowStatus(isLinked: true, isScreenLocked: true) == .locked)
    }

    @Test("recognition needs the vault whatever its server, and shows its address status once linked")
    func recognitionRow() {
        #expect(recognitionRowStatus(isVaultLinked: false, address: .official) == .needsVault)
        #expect(recognitionRowStatus(isVaultLinked: false, address: .custom) == .needsVault)
        #expect(recognitionRowStatus(isVaultLinked: true, address: .official) == .address(.official))
        #expect(recognitionRowStatus(isVaultLinked: true, address: .custom) == .address(.custom))
    }
}
