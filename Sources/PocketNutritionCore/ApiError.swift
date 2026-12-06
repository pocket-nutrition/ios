// SPDX-License-Identifier: MPL-2.0

import Foundation

/// Failures a caller can act on differently, rather than one opaque error.
///
/// None of them carries user-facing wording. The copy deck puts a message in front of the user after
/// `errors.prefix` ("Erreur : {message}" / "Error: {message}"), so that message has to be in the
/// language of the screen: the app's `AppStrings.apiError` words each case, as the Android app does.
/// In Core since website#212, so `pendingOutcome(of:)` can classify them.
public enum ApiError: Error, Equatable, Sendable {
    /// No connection: no network, a host name that does not resolve, no route to the host.
    case offline
    case timedOut
    /// Online, but the host refused or could not be connected to.
    case unreachable
    case badStatus(Int)
    case malformedResponse
}
