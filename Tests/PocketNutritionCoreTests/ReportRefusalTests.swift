// SPDX-License-Identifier: MPL-2.0

import Testing

import PocketNutritionCore

/// Android's `ReportRefusalTest` asserts the same cases.
@Suite("report refusals")
struct ReportRefusalTests {

    @Test("the nutrition server's refusals")
    func server() {
        #expect(classifyReportRefusal(status: 401, errorCode: "account_required", retryAfter: nil) == .signedOut)
        #expect(classifyReportRefusal(status: 401, errorCode: "invalid_token", retryAfter: nil) == .signedOut)
        #expect(classifyReportRefusal(status: 403, errorCode: "account_blocked", retryAfter: nil) == .blocked)
        #expect(classifyReportRefusal(status: 403, errorCode: "vault_not_trusted", retryAfter: nil) == .vaultNotTrusted)
        #expect(classifyReportRefusal(status: 403, errorCode: nil, retryAfter: nil) == .unavailable)
        #expect(classifyReportRefusal(status: 429, errorCode: "quota_exceeded", retryAfter: "120") == .quota(retryAfter: 120))
        #expect(classifyReportRefusal(status: 429, errorCode: nil, retryAfter: "soon") == .quota(retryAfter: nil))
        #expect(classifyReportRefusal(status: 503, errorCode: "vault_unavailable", retryAfter: nil) == .unavailable)
    }

    @Test("the vault's refusals to make a token")
    func vault() {
        #expect(classifyTokenRefusal(classifyVaultHTTP(status: 401)) == .signedOut)
        #expect(classifyTokenRefusal(classifyVaultHTTP(status: 404)) == .vaultTooOld)
        #expect(classifyTokenRefusal(classifyVaultHTTP(status: 503, errorCode: "contributor_tokens_disabled")) == .vaultTooOld)
        #expect(classifyTokenRefusal(classifyVaultHTTP(status: 503)) == .unavailable)
        #expect(classifyTokenRefusal(classifyVaultHTTP(status: 429, retryAfter: "30")) == .quota(retryAfter: 30))
    }

    @Test("the wait is rounded up, in minutes then in hours")
    func wait() {
        #expect(ReportWait(seconds: 0) == .minutes(1))
        #expect(ReportWait(seconds: 61) == .minutes(2))
        #expect(ReportWait(seconds: 3_540) == .minutes(59))
        #expect(ReportWait(seconds: 3_541) == .hours(1))
        #expect(ReportWait(seconds: 3_601) == .hours(2))
        #expect(ReportWait(seconds: 86_400) == .hours(24))
    }
}
