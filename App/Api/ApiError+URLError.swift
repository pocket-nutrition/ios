// SPDX-License-Identifier: MPL-2.0

import Foundation
import PocketNutritionCore

extension ApiError {
    /// What a transport failure means for the person (website#212), the same split as Android's `apiFailure`:
    /// no connection, a host name that does not resolve or a network with no route is `offline`; a host that
    /// refuses or cannot be connected to is `unreachable`; a request that ran out of time is `timedOut`. Anything
    /// else (a bad certificate, a cancelled redirect…) is reported as an unreadable answer, as before.
    init(_ error: URLError) {
        switch error.code {
        case .notConnectedToInternet, .networkConnectionLost, .cannotFindHost, .dnsLookupFailed, .dataNotAllowed,
             .internationalRoamingOff:
            self = .offline
        case .cannotConnectToHost:
            self = .unreachable
        case .timedOut:
            self = .timedOut
        default:
            self = .malformedResponse
        }
    }
}
