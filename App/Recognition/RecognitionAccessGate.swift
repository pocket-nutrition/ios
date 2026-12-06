// SPDX-License-Identifier: MPL-2.0

import Foundation
import PocketNutritionCore
import PocketNutritionVault

/// Whether the recognition server in use takes this account's captures, asked before recording or
/// photographing (website#232). Same rules as Android.
///
/// A server set with a shared key is never asked: the key is not subject to the allow-list. Otherwise a
/// one-minute drop token, minted only for this, proves the account to `GET /access`. When anything is
/// missing or fails (no linked vault, no drop, an older or self-hosted server without the route) the capture
/// goes ahead: the upload is the real gate, and its refusal is shown on the capture's row.
enum RecognitionAccessGate {

    @MainActor
    static func check() async -> RecognitionAccess {
        let configuration = RecognitionSettings.configuration()
        guard configuration.apiKey == nil, let inbox = VaultInbox.live(),
              let grant = try? await inbox.prepareAccessCheck()
        else { return .allowed }
        return await RecognitionClient(configuration: configuration).checkAccess(vault: grant)
    }
}
