// SPDX-License-Identifier: MPL-2.0

import Foundation

// The recognition server's allow-list (website#232). The project's server only takes captures from the vault
// accounts it lists; any other account is refused at `POST /captures` with 403 and the code below, and can
// learn it first with `GET /access`. Same rules as Android.

/// What the app does with a capture the person is about to start.
public enum RecognitionAccess: Equatable, Sendable {
    /// Record or photograph as usual. Also the answer whenever the server did not say "no" plainly.
    case allowed
    /// The server said this account may not use it: show `recognitionClosed` instead of capturing.
    case closed
}

/// The stable code of the server's refusal. Matched together with the 403, never the text.
public let recognitionAccountNotAllowedCode = "account_not_allowed"

/// `GET /access`'s answer. Only a 200 whose JSON says `"allowed": false` closes: a server without the
/// route (404, a self-hosted one), a limit (429), an outage, a refused token or an unreadable body all
/// let the capture go ahead, and the upload itself is then the real gate. `statusCode` is nil when no
/// answer came back at all.
public func recognitionAccess(statusCode: Int?, body: Data?) -> RecognitionAccess {
    guard statusCode == 200, let body,
          let object = try? JSONSerialization.jsonObject(with: body) as? [String: Any],
          let allowed = object["allowed"] as? Bool
    else { return .allowed }
    return allowed ? .allowed : .closed
}

/// Whether an upload's error answer is the allow-list's refusal: 403 with `code: account_not_allowed`.
/// Any other 403 (a proxy, a self-hosted server's own rule) is not.
public func isRecognitionAccountRefusal(statusCode: Int, body: Data?) -> Bool {
    guard statusCode == 403, let body,
          let object = try? JSONSerialization.jsonObject(with: body) as? [String: Any]
    else { return false }
    return object["code"] as? String == recognitionAccountNotAllowedCode
}
