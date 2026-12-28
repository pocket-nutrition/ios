// SPDX-License-Identifier: MPL-2.0

import Foundation

// The link that configures self-hosted servers, usually shown as a QR code:
//
//   pocketnutrition://servers?nutrition=<https URL>&vault=<https URL>&recognition=<https URL>&recognition_key=<key>
//
// Reading it and deciding what it changes, without the app's storage, so Linux CI covers it. Android's
// `ServerLink.kt` follows the same rules. Anyone can make such a link: it is all or nothing, and the app saves
// nothing before the person has seen every address and accepted.

/// One of the three servers a link can carry, in the order Settings lists them.
public enum ServerLinkServer: Equatable, Sendable {
    case nutrition, vault, recognition
}

/// A link that passed every check.
public struct ServerLink: Equatable, Sendable {
    public let nutrition: URL?
    public let vault: URL?
    public let recognition: URL?
    /// A secret: never shown, never logged.
    public let recognitionKey: String?

    /// What the confirmation lists: each server of the link with its host, and its port and path if any.
    public var entries: [(server: ServerLinkServer, address: String)] {
        let urls: [(ServerLinkServer, URL?)] = [(.nutrition, nutrition), (.vault, vault), (.recognition, recognition)]
        return urls.compactMap { server, url in url.map { (server, linkAddress($0)) } }
    }
}

extension ServerLink: CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    /// Never prints the key.
    public var description: String { "ServerLink(\(entries.map(\.address).joined(separator: ", ")))" }
    public var debugDescription: String { description }
    public var customMirror: Mirror { Mirror(self, children: ["servers": entries.map(\.address)]) }
}

private let linkScheme = "pocketnutrition"
private let maxKeyLength = 512
/// Longer addresses would push the other servers and the warning out of the confirmation's view.
private let maxAddressLength = 100

/// Whether an opened URL is one of the app's own links, whatever it says: such a URL is never a dish file.
public func isPocketNutritionLink(_ raw: String) -> Bool {
    raw.lowercased().hasPrefix(linkScheme + ":")
}

/// The servers of a link, or nil when anything in it is wrong: another link, no server, an address or a key that
/// cannot be used, a key without a recognition server, a parameter given twice. Unknown parameters are ignored,
/// so a printed QR code keeps working as the format grows.
public func parseServerLink(_ raw: String) -> ServerLink? {
    // A fragment means an unencoded "#", which would silently cut a key short.
    guard !raw.contains("#") else { return nil }
    let parts = raw.split(separator: "?", maxSplits: 1, omittingEmptySubsequences: false)
    let target = parts[0].lowercased()
    guard parts.count == 2, target == "\(linkScheme)://servers" || target == "\(linkScheme)://servers/" else { return nil }

    var values: [String: String] = [:]
    for pair in parts[1].split(separator: "&") {
        let halves = pair.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
        let name = String(halves[0])
        guard ["nutrition", "vault", "recognition", "recognition_key"].contains(name) else { continue }
        guard halves.count == 2, values[name] == nil, let value = String(halves[1]).removingPercentEncoding,
              isVisibleASCII(value)
        else { return nil }
        values[name] = value
    }

    var urls: [String: URL] = [:]
    for name in ["nutrition", "vault", "recognition"] {
        guard let value = values[name] else { continue }
        guard let url = linkServerURL(value) else { return nil }
        urls[name] = url
    }
    guard !urls.isEmpty else { return nil }
    let key = values["recognition_key"]
    if let key { guard urls["recognition"] != nil, key.utf8.count <= maxKeyLength else { return nil } }
    return ServerLink(
        nutrition: urls["nutrition"], vault: urls["vault"], recognition: urls["recognition"], recognitionKey: key)
}

/// An address all three settings accept, written plainly. Stricter than the settings, so that both apps read a
/// link the same way and the confirmation shows exactly where the data goes: a host name or an IPv4 address, a
/// port, a path without escapes.
private func linkServerURL(_ value: String) -> URL? {
    guard value.utf8.count <= maxAddressLength, let url = validatedVaultServerURL(value),
          nutritionServerURL(url.absoluteString) != nil, validatedRecognitionServerURL(url.absoluteString) != nil,
          let match = value.wholeMatch(of: #/(?i:https)://([A-Za-z0-9.-]+)(?::([0-9]{1,5}))?(?:/[A-Za-z0-9._~/-]*)?/#),
          isPlainHost(String(match.1)), match.2.map({ (1...65535).contains(Int($0) ?? 0) }) ?? true
    else { return nil }
    return url
}

/// A host name whose last label starts with a letter, or an IPv4 address.
private func isPlainHost(_ host: String) -> Bool {
    let labels = host.split(separator: ".", omittingEmptySubsequences: false)
    guard labels.allSatisfy({ !$0.isEmpty && !$0.hasPrefix("-") && !$0.hasSuffix("-") }) else { return false }
    if labels.last?.first?.isLetter == true { return true }
    return labels.count == 4 && labels.allSatisfy { $0.count <= 3 && $0.allSatisfy(\.isNumber) && Int($0) ?? 256 < 256 }
}

/// Visible ASCII only: what an HTTP header can carry for a key, and no look-alike letters in a host.
private func isVisibleASCII(_ value: String) -> Bool {
    !value.isEmpty && value.utf8.allSatisfy { (0x21...0x7E).contains($0) }
}

/// What accepting a link did.
public enum ServerLinkOutcome: Equatable, Sendable {
    /// The recognition server or its key could not be stored: nothing was changed.
    case failed
    case applied(vault: ServerLinkVaultOutcome)
}

public enum ServerLinkVaultOutcome: Equatable, Sendable {
    /// No vault in the link, or the one this phone is already linked to.
    case unchanged
    /// The address was saved: the vault screen opens, to create an account or log in.
    case open
    /// The phone is linked to another vault and stays so. `recognitionMayRefuse`: the link also set a recognition
    /// server, which may not trust the vault in use.
    case kept(current: String, requested: String, recognitionMayRefuse: Bool)
}

/// Applies an accepted link through the app's own settings. Recognition goes first: its key is the only thing that
/// can fail to be stored, and nothing else has changed then. A linked vault session is never touched.
public func applyServerLink(
    _ link: ServerLink, linkedVault: URL?,
    saveRecognition: (URL, String?) -> Bool, saveNutrition: (URL) -> Void, saveVault: (URL) -> Void
) -> ServerLinkOutcome {
    if let recognition = link.recognition {
        guard saveRecognition(recognition, link.recognitionKey) else { return .failed }
    }
    if let nutrition = link.nutrition { saveNutrition(nutrition) }
    guard let vault = link.vault else { return .applied(vault: .unchanged) }
    guard let linkedVault else {
        saveVault(vault)
        return .applied(vault: .open)
    }
    guard !isSameServer(vault, linkedVault) else { return .applied(vault: .unchanged) }
    return .applied(vault: .kept(
        current: linkAddress(linkedVault), requested: linkAddress(vault),
        recognitionMayRefuse: link.recognition != nil))
}

/// The address as the person must read it: host, port and path as written, without `https://`, the default port or
/// a trailing slash. Read from the text because `URLComponents` turns a punycode host (`xn--…`) back into the
/// letters it stands for, which can look exactly like another server's name.
private func linkAddress(_ url: URL) -> String {
    let (authority, path) = splitAddress(url)
    return authority + path
}

/// Same host (without case), port and path.
private func isSameServer(_ a: URL, _ b: URL) -> Bool {
    let (one, other) = (splitAddress(a), splitAddress(b))
    return one.authority.lowercased() == other.authority.lowercased() && one.path == other.path
}

private func splitAddress(_ url: URL) -> (authority: String, path: String) {
    let text = url.absoluteString.dropFirst("https://".count)
    var authority = String(text.prefix { $0 != "/" })
    var path = String(text.dropFirst(authority.count))
    if authority.hasSuffix(":443") { authority.removeLast(4) }
    while path.hasSuffix("/") { path.removeLast() }
    return (authority, path)
}
