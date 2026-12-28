// SPDX-License-Identifier: MPL-2.0

import Foundation

/// The nutrition server address a person typed, as a usable URL, or `nil` when it cannot be used.
///
/// It must be `https` with a host. A bare host like `192.168.1.5` would otherwise become a relative path
/// with no server at all. `http` is refused: App Transport Security blocks it, so an `http://`
/// server could never be reached and the failure would read as an unreadable answer. Same rule as the vault
/// and recognition servers, and as Android's `isValidServerUrl`.
public func nutritionServerURL(_ raw: String) -> URL? {
    guard let url = URL(string: raw),
          url.scheme?.lowercased() == "https",
          let host = url.host, !host.isEmpty
    else { return nil }
    return url
}

/// The name a report's token is made for: the host the phone really contacts, with the port when it is not
/// 443. The nutrition server refuses a token made for another name, so a server that receives one cannot use
/// it elsewhere. Taken from the address in Settings, never from what a server says about itself.
public func nutritionServerAudience(_ base: URL) -> String? {
    guard let components = URLComponents(url: base, resolvingAgainstBaseURL: false),
          let host = components.percentEncodedHost?.lowercased(), !host.isEmpty
    else { return nil }
    // An IPv6 literal must keep its brackets, or its colons read as a port.
    let name = host.contains(":") && !host.hasPrefix("[") ? "[\(host)]" : host
    guard let port = components.port, port != 443 else { return name }
    return "\(name):\(port)"
}
