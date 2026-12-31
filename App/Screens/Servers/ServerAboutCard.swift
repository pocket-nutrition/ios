// SPDX-License-Identifier: MPL-2.0

import SwiftUI
import PocketNutritionCore

/// "À propos de ce serveur", the current server on the recognition screen of Settings › Serveurs: what the server
/// in use says about itself (name, operator, description, privacy policy, version), each line left out when the
/// server gives none. "Présenté par {host}" under the title says the card is the server's words, not the app's;
/// only the title, that line, the chip, the privacy link's label and "Version …" are the app's.
///
/// The privacy link goes through the same confirmation as a message's "En savoir plus": the address is the
/// server's, so the person sees it before leaving the app.
struct ServerAboutCard: View {
    @Environment(\.pnTheme) private var theme

    let card: ServerCard
    /// The host of the server address set here, which names the server in "Présenté par" and the link confirmation.
    let host: String
    /// "Officiel" or "Personnalisé", decided by the address, never by what the card says.
    let status: ServerAddressStatus

    @State private var link: OpenLinkRequest?

    var body: some View {
        let t = Strings.active
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(t.recognitionServerAboutTitle)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(theme.foreground)
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 8)
                    ServerStatusChip(address: status)
                }
                Label(t.serversCardFrom(host), systemImage: "server.rack")
                    .font(.caption)
                    .foregroundStyle(theme.foregroundSoft)
                    .labelStyle(ServerSourceLabelStyle())
            }
            Divider()
            if let name = card.name {
                Text(name)
                    .font(.headline)
                    .foregroundStyle(theme.foreground)
            }
            if let operatorName = card.operatorName {
                Text(operatorName)
                    .font(.footnote)
                    .foregroundStyle(theme.foregroundSoft)
            }
            if let description = card.description {
                Text(description)
                    .font(.footnote)
                    .foregroundStyle(theme.foreground)
            }
            if let url = card.privacyURL {
                Button {
                    link = OpenLinkRequest(url: url, host: host)
                } label: {
                    HStack(spacing: 6) {
                        Text(t.recognitionServerPrivacyPolicy)
                        Image(systemName: "arrow.up.right").accessibilityHidden(true)
                    }
                }
                .font(.footnote)
                .foregroundStyle(theme.accent)
                .accessibilityIdentifier("server-about-privacy")
            }
            if let version = card.version {
                Text(t.recognitionServerVersion(version))
                    .font(.caption)
                    .foregroundStyle(theme.foregroundSoft)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .pnCard()
        .openLinkConfirmation($link)
    }
}

/// A small icon tight against its caption.
private struct ServerSourceLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 4) {
            configuration.icon.accessibilityHidden(true)
            configuration.title
        }
    }
}
