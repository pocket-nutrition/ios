// SPDX-License-Identifier: MPL-2.0

import SwiftUI
import PocketNutritionCore

/// Settings › Serveurs › Reconnaissance photo et voix, top to bottom: the vault reminder while none is linked
/// (results come back through it); "Comment ça marche", folded; the server in use, as its own card or, when it
/// gives none, its address; then "Utiliser un autre serveur", folded, with the address, the API key (masked,
/// in the Keychain), the trust line, "Enregistrer" and "Revenir au serveur officiel".
///
/// Same storage, validation and errors as before (`RecognitionSettings`). Saving reads the server's card and
/// messages at once (`ServerNoticeStore.refresh`); opening this screen reads nothing.
struct RecognitionServerView: View {
    @Environment(\.pnTheme) private var theme

    @State private var isVaultLinked = ServerSettingsReading.isVaultLinked
    @State private var status = ServerSettingsReading.recognitionStatus
    @State private var host = ServerSettingsReading.recognitionHost
    @State private var showVault = false

    @State private var urlInput: String = RecognitionSettings.rawURL ?? ""
    @State private var keyInput = ""
    @State private var hasKey = RecognitionSettings.hasApiKey()
    @State private var message: String?
    @State private var isMessageError = false

    var body: some View {
        let t = Strings.active
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ServerScreenTitle(text: t.serversRecognitionTitle, bleed: 20, below: 16)
                if !isVaultLinked { vaultReminder }
                FoldingCard(title: t.serversHowTitle, identifier: "recognition-how") { howSteps }
                currentServer
                FoldingCard(
                    title: t.serversOtherServer, subtitle: t.serversOtherServerHint,
                    identifier: "recognition-other-server"
                ) {
                    otherServerContent
                }
            }
            .padding(20)
            .pnHeaderBand(overlapsCard: false)
        }
        .pnScreen()
        .pnBackControl()
        .serverScreenNavigation(t.serversRecognitionTitle)
        .onAppear(perform: reload)
        // A server link was accepted over this screen: the fields too, or saving them would undo it.
        .onChange(of: ServerLinkFlow.shared.revision) { _, _ in
            urlInput = RecognitionSettings.rawURL ?? ""
            keyInput = ""
            hasKey = RecognitionSettings.hasApiKey()
            message = nil
            reload()
        }
        .sheet(isPresented: $showVault, onDismiss: reload) { VaultView().pnSheet() }
    }

    // MARK: - Sections

    /// The add screen's line, with a button that says what it turns on.
    private var vaultReminder: some View {
        let t = Strings.active
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "lock")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(theme.foreground)
                    .frame(width: 32, height: 32)
                    .background(theme.cardBackground.opacity(0.7), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .accessibilityHidden(true)
                Text(t.addScreenVaultLine)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(theme.foreground)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button(t.serversActivateVault) { showVault = true }
                .buttonStyle(PrimaryButtonStyle())
                .accessibilityIdentifier("recognition-activate-vault")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(theme.warnSoft, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var howSteps: some View {
        let t = Strings.active
        return VStack(alignment: .leading, spacing: 10) {
            ForEach(Array([t.serversHowStep1, t.serversHowStep2, t.serversHowStep3].enumerated()), id: \.offset) { index, step in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text("\(index + 1)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(theme.onOkSoft)
                        .frame(width: 20, height: 20)
                        .background(Circle().fill(theme.okSoft))
                        .accessibilityHidden(true)
                    Text(step)
                        .font(.footnote)
                        .foregroundStyle(theme.foreground)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    /// The server's own card when it gives one, its address otherwise.
    @ViewBuilder
    private var currentServer: some View {
        if let card = ServerNoticeStore.shared.card {
            ServerAboutCard(card: card, host: host, status: status)
        } else {
            ServerAddressHeader(host: host, status: status)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
                .pnCard()
        }
    }

    @ViewBuilder
    private var otherServerContent: some View {
        let t = Strings.active
        VStack(alignment: .leading, spacing: 6) {
            ServerFieldLabel(text: t.serversAddressLabel)
            TextField(defaultRecognitionServerURL, text: $urlInput)
                .textFieldStyle(.roundedBorder)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.URL)
                .font(.footnote)
                .accessibilityLabel(t.serversAddressLabel)
                .accessibilityIdentifier("recognition-address")
        }
        VStack(alignment: .leading, spacing: 6) {
            ServerFieldLabel(text: t.serversApiKeyLabel)
            // The key itself is never shown back: once one is saved, the field says so and stays empty.
            SecureField(hasKey ? t.serversKeyKeepHint : "", text: $keyInput)
                .textFieldStyle(.roundedBorder)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .font(.footnote)
                .accessibilityLabel(t.serversApiKeyLabel)
                .accessibilityIdentifier("recognition-key")
        }
        if let message {
            Text(message)
                .font(.footnote)
                .foregroundStyle(isMessageError ? theme.danger : theme.foregroundSoft)
        }
        Text(t.serversOwnServerTrustHint)
            .font(.footnote)
            .foregroundStyle(theme.foregroundSoft)
            .fixedSize(horizontal: false, vertical: true)
        Button(t.serversSave) { save() }
            .buttonStyle(PrimaryButtonStyle())
            .accessibilityIdentifier("recognition-save")
        if status == .custom {
            BackToOfficialButton { backToOfficial() }
        }
    }

    // MARK: - Actions

    private func save() {
        let t = Strings.active
        do {
            try RecognitionSettings.save(urlText: urlInput, apiKey: keyInput)
            // A typed key is now stored; an empty field on a new host has dropped the old one.
            hasKey = RecognitionSettings.hasApiKey()
            keyInput = ""
            message = t.serversSaved
            isMessageError = false
            reload()
            // A server saved here is read at once, linked vault or not: its card shows above, and its messages
            // wait on the add screen.
            Task { await ServerNoticeStore.shared.refresh() }
        } catch {
            isMessageError = true
            switch error {
            case .invalidURL: message = t.serversAddressInvalid
            case .keychain: message = t.serversKeySaveFailed
            }
        }
    }

    /// Removes the address and the key: the official server again, which needs no key.
    private func backToOfficial() {
        keyInput = ""
        guard RecognitionSettings.clear() else {
            message = Strings.active.serversKeyClearFailed
            isMessageError = true
            return
        }
        urlInput = ""
        hasKey = false
        message = nil
        reload()
    }

    private func reload() {
        isVaultLinked = ServerSettingsReading.isVaultLinked
        status = ServerSettingsReading.recognitionStatus
        host = ServerSettingsReading.recognitionHost
    }
}
