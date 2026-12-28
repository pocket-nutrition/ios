// SPDX-License-Identifier: MPL-2.0

import Foundation

/// True when the server host differs, so a key saved for the old host must not be sent to the new one.
///
/// With no host on record the answer depends on whether a key exists: a Keychain item survives an app
/// reinstall while the saved URL does not, and such a key has no known host to be trusted for.
public func recognitionHostChanged(from old: String?, to new: String, hasStoredKey: Bool = false) -> Bool {
    guard let old else { return hasStoredKey }
    let oldHost = URLComponents(string: old)?.host?.lowercased()
    let newHost = URLComponents(string: new)?.host?.lowercased()
    return oldHost == nil || oldHost != newHost
}

/// What saving the recognition server does with the API key. As Android's `recognitionKeyOnSave`.
public enum RecognitionKeyOnSave: Equatable, Sendable {
    /// Leave the Keychain as it is: the host is unchanged, or there is no key to protect.
    case keep
    /// Store the key typed in, for the address being saved.
    case replace
    /// Delete the stored key: it was saved for another host and is never sent to this one.
    case drop
}

/// The key rule on save. A key typed in is stored for the new address. Left empty, it keeps the stored key while
/// the host stays the same, and drops it when the host changes, so moving to a keyless server needs no key and a
/// key never follows the address to another host. With no host on record a stored key is dropped too (see
/// `recognitionHostChanged`).
public func recognitionKeyOnSave(
    from old: String?, to new: String, typedKey: String, hasStoredKey: Bool
) -> RecognitionKeyOnSave {
    if !typedKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return .replace }
    guard hasStoredKey, recognitionHostChanged(from: old, to: new, hasStoredKey: true) else { return .keep }
    return .drop
}
