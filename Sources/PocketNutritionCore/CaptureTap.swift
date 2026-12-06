// SPDX-License-Identifier: MPL-2.0

/// What a tap on the meal builder's microphone or camera leads to. Dictation and photo results come back
/// through the vault, so without a linked account a capture would have nowhere to go. Same rule as
/// Android's `captureTap`.
public enum CaptureTap: Equatable, Sendable {
    /// Whether an account is linked is not known yet: the tap does nothing.
    case wait
    /// No vault account: one sentence says why, with a button to set the vault up.
    case explainVault
    case capture
}

/// `vaultLinked` is nil until the session has been read.
public func captureTap(vaultLinked: Bool?) -> CaptureTap {
    switch vaultLinked {
    case nil: .wait
    case false?: .explainVault
    case true?: .capture
    }
}

/// The lock badge on the microphone and the camera: shown once the app knows no vault is linked, never
/// while it is still finding out (a person with an account must not see it flash).
public func showsCaptureVaultLock(vaultLinked: Bool?) -> Bool {
    captureTap(vaultLinked: vaultLinked) == .explainVault
}
