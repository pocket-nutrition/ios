// SPDX-License-Identifier: MPL-2.0

/// Why a report (`POST /feedback`) was not taken, so the screen can say what to do about it. Android's
/// `ReportRefusal.kt` holds the same rules.
public enum ReportRefusal: Error, Equatable, Sendable {
    /// The phone is linked to no vault account.
    case accountNeeded
    /// This device's key, or the token made from it, is no longer accepted.
    case signedOut
    case blocked
    /// The account sent as many reports as allowed. Seconds to wait, when the server said.
    case quota(retryAfter: Int?)
    /// The nutrition server does not accept accounts of this vault server.
    case vaultNotTrusted
    /// The vault server cannot make the token a report needs: too old, or not set up for it.
    case vaultTooOld
    /// Anything else: worth trying again later.
    case unavailable
}

/// Reads the nutrition server's refusal. `errorCode` is the body's `error`.
public func classifyReportRefusal(status: Int, errorCode: String?, retryAfter: String?) -> ReportRefusal {
    switch (status, errorCode) {
    case (401, _): .signedOut
    case (403, "account_blocked"): .blocked
    case (403, "vault_not_trusted"): .vaultNotTrusted
    case (429, _): .quota(retryAfter: retryAfter.flatMap { Int($0) })
    default: .unavailable
    }
}

/// Reads the vault's refusal to make a token for a report.
public func classifyTokenRefusal(_ outcome: VaultHTTPOutcome) -> ReportRefusal {
    switch outcome {
    case .unauthorized: .signedOut
    case .tooManyAttempts(let retryAfter): .quota(retryAfter: retryAfter)
    // 404: a vault from before reports needed an account. 503: `contributor_tokens_disabled`.
    case .other(404), .other(503): .vaultTooOld
    default: .unavailable
    }
}

/// How long to wait, in the unit a person reads: minutes under an hour, hours above. Rounded up, so trying
/// again at the time given works.
public enum ReportWait: Equatable, Sendable {
    case minutes(Int)
    case hours(Int)

    public init(seconds: Int) {
        let minutes = max(1, (seconds + 59) / 60)
        self = minutes < 60 ? .minutes(minutes) : .hours((minutes + 59) / 60)
    }
}
