// SPDX-License-Identifier: MPL-2.0

import Foundation

// Why a food is still waiting for its figures after `POST /nutrition` failed (website#212). Android has the same
// rules with the same test cases (`PendingOutcome.kt`, `PendingOutcomeTest`).

/// What the retry line says while a food waits: "Hors ligne" or "Serveur injoignable".
public enum PendingReason: Equatable, Sendable {
    case offline
    case unreachable
}

/// What a failed request means for the food it asked about.
public enum PendingOutcome: Equatable, Sendable {
    /// Asked again in 30 s, the line saying why.
    case retry(PendingReason)
    /// The request itself is wrong (a 4xx): asking again would get the same answer, so the food is written
    /// unavailable, as a food the server cannot compute, and nothing more is asked for it.
    case unavailable
}

/// The outcome of a failed request for a pending food.
///
/// - No connection is "Hors ligne".
/// - A timeout, a refused connection, a 5xx, a 408 or a 429 is "Serveur injoignable": the phone is online and
///   the server may answer later. So is an unreadable answer, which is what a captive portal or a proxy's page
///   looks like.
/// - Any other status (a 4xx) is `unavailable`.
public func pendingOutcome(of failure: ApiError) -> PendingOutcome {
    switch failure {
    case .offline:
        .retry(.offline)
    case .timedOut, .unreachable, .malformedResponse:
        .retry(.unreachable)
    case .badStatus(let code):
        code >= 500 || code == 408 || code == 429 ? .retry(.unreachable) : .unavailable
    }
}
