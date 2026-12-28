// SPDX-License-Identifier: MPL-2.0

import Foundation
import PocketNutritionCore
import PocketNutritionStrings
import PocketNutritionVault

/// Sends a report with the account this phone is linked to.
///
/// The device key never leaves for the nutrition server: the vault trades it for a token that lasts an hour
/// and only says "this account may send reports", and that token is what the report carries. It is made for
/// the server in Settings: another one refuses it.
enum ReportSender {

    static var hasAccount: Bool { session() != nil }

    /// Throws a `ReportRefusal`, or `CancellationError` when the screen went away.
    static func send(_ report: FeedbackRequest) async throws {
        guard let session = session() else { throw ReportRefusal.accountNeeded }
        guard let audience = nutritionServerAudience(ApiSettings.baseURL) else { throw ReportRefusal.unavailable }
        do {
            let vault = VaultClient(baseURL: session.serverURL)
            let token = try await vault.createContributorToken(apiKey: session.apiKey, audience: audience)
            try await PocketNutritionApi.shared.submitFeedback(report, token: token.token, vaultURL: session.serverURL)
        } catch is CancellationError {
            throw CancellationError()
        } catch let refusal as ReportRefusal {
            throw refusal
        } catch VaultError.outcome(let outcome) {
            throw classifyTokenRefusal(outcome)
        } catch {
            throw ReportRefusal.unavailable
        }
    }

    private static func session() -> VaultStoredSession? {
        VaultSessionStore(secrets: KeychainSecretStore.vaultSession).load()
    }
}

extension AppTexts {
    func reportRefusalText(_ refusal: ReportRefusal) -> String {
        switch refusal {
        case .accountNeeded: feedbackAccountBody
        case .signedOut: vaultErrDeviceRevoked
        case .blocked: feedbackErrBlocked
        case .quota(let retryAfter):
            switch retryAfter.map(ReportWait.init(seconds:)) {
            case .minutes(let minutes): feedbackErrQuotaMinutes(minutes)
            case .hours(let hours): feedbackErrQuotaHours(hours)
            case nil: feedbackFailure
            }
        case .vaultNotTrusted: feedbackErrVaultNotTrusted
        case .vaultTooOld: feedbackErrVaultTooOld
        case .unavailable: feedbackFailure
        }
    }
}
