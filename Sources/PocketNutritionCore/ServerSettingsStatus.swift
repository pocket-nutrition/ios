// SPDX-License-Identifier: MPL-2.0

import Foundation

// What the Servers screen of Settings says about each server: whether an address is the official one, the
// vault's state, and whether recognition can run at all. Decided here, without the app's storage, so Linux CI
// covers it; the app reads its settings and passes them in. Android decides the same cases the same way.

/// Whether an address is the official one ("Officiel") or one the person set ("Personnalisé").
public enum ServerAddressStatus: Equatable, Sendable {
    case official
    case custom
}

/// "Officiel" when the address in use is the official one. Scheme and host are compared without case, and a
/// trailing slash does not count: `https://API.pocketnutrition.org/` is still the official server. Anything
/// else (another host, port or path) is a custom server.
public func serverAddressStatus(current: URL, official: URL) -> ServerAddressStatus {
    serverAddressKey(current) == serverAddressKey(official) ? .official : .custom
}

/// The Servers card at the root of Settings: "au moins un serveur personnalisé" as soon as either the
/// nutrition data or the recognition address is not the official one. The vault's address is not counted: it
/// is set when the vault is turned on, on the vault screen.
public func serversSummaryStatus(
    nutrition: ServerAddressStatus, recognition: ServerAddressStatus
) -> ServerAddressStatus {
    nutrition == .official && recognition == .official ? .official : .custom
}

/// The vault row's chip.
public enum VaultRowStatus: Equatable, Sendable {
    /// No session on this phone: never linked, logged out, or logged out by session expiry. A two-factor
    /// sign-in still waiting for its code is this state too, since nothing is linked yet.
    case off
    /// A session is open.
    case on
    /// A session is open but the vault screens are behind Face ID after expiry. Sync and recognition carry on.
    case locked
}

public func vaultRowStatus(isLinked: Bool, isScreenLocked: Bool) -> VaultRowStatus {
    guard isLinked else { return .off }
    return isScreenLocked ? .locked : .on
}

/// The recognition row's chip: "Nécessite le coffre-fort" while no vault is linked, whatever the server, since
/// results come back through the vault; otherwise whether its address is the official one. A locked vault
/// screen does not stop recognition.
public enum RecognitionRowStatus: Equatable, Sendable {
    case needsVault
    case address(ServerAddressStatus)
}

public func recognitionRowStatus(isVaultLinked: Bool, address: ServerAddressStatus) -> RecognitionRowStatus {
    isVaultLinked ? .address(address) : .needsVault
}

private func serverAddressKey(_ url: URL) -> String {
    guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
        return url.absoluteString
    }
    components.scheme = components.scheme?.lowercased()
    components.host = components.host?.lowercased()
    while components.path.hasSuffix("/") { components.path.removeLast() }
    return components.string ?? url.absoluteString
}
