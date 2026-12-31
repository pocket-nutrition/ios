// SPDX-License-Identifier: MPL-2.0

import SwiftUI
import PocketNutritionCore

/// Settings › Serveurs › Données nutritionnelles: the nutrition API in use, what it is for, and a folded
/// "Utiliser un autre serveur" to point the app at another one. No key and no trust line: this server never
/// receives photos or recordings. Same storage and validation as before (`ApiSettings`).
struct NutritionServerView: View {
    @Environment(\.pnTheme) private var theme

    /// Prefilled with whatever was last saved, valid or not — see `ApiSettings.customRawValue`.
    @State private var addressInput: String = ApiSettings.customRawValue ?? ""
    @State private var isAddressInvalid = false
    @State private var status = ServerSettingsReading.nutritionStatus
    @State private var host = ServerSettingsReading.nutritionHost

    var body: some View {
        let t = Strings.active
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ServerScreenTitle(text: t.serversNutritionTitle, bleed: 20, below: 16)
                VStack(alignment: .leading, spacing: 12) {
                    ServerAddressHeader(host: host, status: status)
                    Divider()
                    Text(t.serversNutritionBody)
                        .font(.footnote)
                        .foregroundStyle(theme.foreground)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
                .pnCard()

                FoldingCard(
                    title: t.serversOtherServer, subtitle: t.serversOtherServerHintNutrition,
                    identifier: "nutrition-other-server"
                ) {
                    otherServerContent
                }
            }
            .padding(20)
            .pnHeaderBand(overlapsCard: false)
        }
        .pnScreen()
        .pnBackControl()
        .serverScreenNavigation(t.serversNutritionTitle)
        // A server link was accepted over this screen: the field too, or saving it would undo it.
        .onChange(of: ServerLinkFlow.shared.revision) { _, _ in
            addressInput = ApiSettings.customRawValue ?? ""
            isAddressInvalid = false
            reload()
        }
    }

    @ViewBuilder
    private var otherServerContent: some View {
        let t = Strings.active
        VStack(alignment: .leading, spacing: 6) {
            ServerFieldLabel(text: t.serversAddressLabel)
            // The official server doubles as the placeholder, greyed out and gone once an override is typed.
            TextField(PocketNutritionApi.defaultBaseURL.absoluteString, text: $addressInput)
                .textFieldStyle(.roundedBorder)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.URL)
                .font(.footnote)
                .accessibilityLabel(t.serversAddressLabel)
                .accessibilityIdentifier("nutrition-address")
        }
        if isAddressInvalid {
            Text(t.serversAddressInvalidNutrition)
                .font(.footnote)
                .foregroundStyle(theme.danger)
        }
        Button(t.serversUseAddress) { apply() }
            .buttonStyle(PrimaryButtonStyle())
            .accessibilityIdentifier("nutrition-use-address")
        if status == .custom {
            BackToOfficialButton { backToOfficial() }
        }
    }

    private func apply() {
        let accepted = ApiSettings.setCustomBaseURL(addressInput)
        isAddressInvalid = !accepted
        // An emptied field is a reset (`ApiSettings.setCustomBaseURL`): show it as one.
        if accepted && addressInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            addressInput = ""
        }
        reload()
    }

    private func backToOfficial() {
        ApiSettings.reset()
        addressInput = ""
        isAddressInvalid = false
        reload()
    }

    private func reload() {
        status = ServerSettingsReading.nutritionStatus
        host = ServerSettingsReading.nutritionHost
    }
}
