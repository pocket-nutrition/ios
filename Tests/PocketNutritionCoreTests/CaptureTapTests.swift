// SPDX-License-Identifier: MPL-2.0

import Testing

@testable import PocketNutritionCore

/// The microphone and the camera of the meal builder, with and without a vault account. Same cases as
/// Android's `CaptureTapTest`.
@Suite("capture tap")
struct CaptureTapTests {

    @Test("without a vault account a tap explains the vault, and the buttons show a lock")
    func noVault() {
        #expect(captureTap(vaultLinked: false) == .explainVault)
        #expect(showsCaptureVaultLock(vaultLinked: false))
    }

    @Test("with a vault account a tap captures, with no lock")
    func linked() {
        #expect(captureTap(vaultLinked: true) == .capture)
        #expect(!showsCaptureVaultLock(vaultLinked: true))
    }

    @Test("nothing happens and no lock shows until the session has been read")
    func unknown() {
        #expect(captureTap(vaultLinked: nil) == .wait)
        #expect(!showsCaptureVaultLock(vaultLinked: nil))
    }
}
