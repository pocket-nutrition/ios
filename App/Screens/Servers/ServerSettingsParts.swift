// SPDX-License-Identifier: MPL-2.0

import SwiftUI
import PocketNutritionCore
import PocketNutritionVault

/// What Settings › Serveurs reads from the app's existing settings, in one place. Nothing new is stored: the
/// nutrition and recognition addresses are the overrides Settings always kept, the vault is its Keychain
/// session. Every decision is `PocketNutritionCore/ServerSettingsStatus.swift`.
enum ServerSettingsReading {

    static var nutritionStatus: ServerAddressStatus {
        serverAddressStatus(current: ApiSettings.baseURL, official: PocketNutritionApi.defaultBaseURL)
    }

    static var nutritionHost: String { serverDisplayHost(base: ApiSettings.baseURL) }

    static var recognitionStatus: ServerAddressStatus {
        guard let official = validatedRecognitionServerURL(defaultRecognitionServerURL) else { return .official }
        return serverAddressStatus(current: RecognitionSettings.baseURL, official: official)
    }

    static var recognitionHost: String { serverDisplayHost(base: RecognitionSettings.baseURL) }

    static var summaryStatus: ServerAddressStatus {
        serversSummaryStatus(nutrition: nutritionStatus, recognition: recognitionStatus)
    }

    /// The same test as the add screen's tiles: a vault session on this phone.
    static var isVaultLinked: Bool { VaultInbox.live() != nil }

    /// The linked vault's host, or the official vault's while none is linked.
    static var vaultHost: String {
        guard let session = VaultSessionStore(secrets: KeychainSecretStore.vaultSession).load() else {
            return VaultSettings.defaultServerHost
        }
        return serverDisplayHost(base: session.serverURL)
    }
}

/// A row's or an address's state, as a small pill: green for what is on and official, sand otherwise.
struct ServerStatusChip: View {
    @Environment(\.pnTheme) private var theme

    enum Tone { case ok, neutral }

    let text: String
    let tone: Tone
    var systemImage: String?

    var body: some View {
        HStack(spacing: 4) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.system(size: 10, weight: .semibold))
                    .accessibilityHidden(true)
            }
            Text(text)
                .font(.caption.weight(.semibold))
                .lineLimit(1)
        }
        .foregroundStyle(tone == .ok ? theme.onOkSoft : theme.onWarnSoft)
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(tone == .ok ? theme.okSoft : theme.warnSoft, in: Capsule())
    }

    /// "Officiel" or "Personnalisé".
    init(address: ServerAddressStatus) {
        let t = Strings.active
        text = address == .official ? t.serversStatusOfficial : t.serversStatusCustom
        tone = address == .official ? .ok : .neutral
    }

    init(text: String, tone: Tone, systemImage: String? = nil) {
        self.text = text
        self.tone = tone
        self.systemImage = systemImage
    }
}

/// A card whose content folds under its title: "Comment ça marche" and "Utiliser un autre serveur". Folded by
/// default; the whole header is the button.
struct FoldingCard<Content: View>: View {
    @Environment(\.pnTheme) private var theme

    let title: String
    var subtitle: String?
    var identifier: String
    @ViewBuilder let content: () -> Content

    @State private var isExpanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button {
                isExpanded.toggle()
            } label: {
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(theme.foreground)
                        if let subtitle {
                            Text(subtitle)
                                .font(.caption)
                                .foregroundStyle(theme.foregroundSoft)
                        }
                    }
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.down")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(theme.foregroundSoft)
                        .rotationEffect(.degrees(isExpanded ? 180 : 0))
                        .accessibilityHidden(true)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier(identifier)

            if isExpanded {
                Divider()
                content()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .pnCard()
    }
}

/// "Adresse du serveur", the host in use and its chip: the top of the nutrition data screen, and the
/// recognition screen's current server when it gives no card.
struct ServerAddressHeader: View {
    @Environment(\.pnTheme) private var theme

    let host: String
    let status: ServerAddressStatus

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            // The chip sits on the label's line, so a long host keeps the whole width.
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(Strings.active.serversAddressLabel)
                    .font(.caption)
                    .foregroundStyle(theme.foregroundSoft)
                Spacer(minLength: 8)
                ServerStatusChip(address: status)
            }
            Text(host)
                .font(.headline)
                .foregroundStyle(theme.foreground)
                .lineLimit(2)
                .textSelection(.enabled)
        }
        .accessibilityElement(children: .combine)
    }
}

/// A small caption above a field, as in the mockup's "Adresse du serveur" and "Clé d'API, si nécessaire".
struct ServerFieldLabel: View {
    @Environment(\.pnTheme) private var theme
    let text: String
    var body: some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(theme.foregroundSoft)
    }
}

/// "Revenir au serveur officiel": a quiet text button under the primary one.
struct BackToOfficialButton: View {
    @Environment(\.pnTheme) private var theme
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Label(Strings.active.serversBackToOfficial, systemImage: "arrow.counterclockwise")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(theme.foreground)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("servers-back-to-official")
    }
}

/// The square icon in front of a row or a callout.
struct ServerIconBadge: View {
    @Environment(\.pnTheme) private var theme
    let systemImage: String
    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: 15, weight: .medium))
            .foregroundStyle(theme.tint)
            .frame(width: 32, height: 32)
            .background(theme.surfaceSoft, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// The title of a server's screen, written in the scrolling content rather than as the bar's large title:
/// "Reconnaissance photo et voix" does not fit one line of the large title, which truncates, so it wraps here
/// in the same serif. The bar keeps the title for the back button and VoiceOver, without showing it.
///
/// It is the page's header all the same: the band continues behind it, and under the top of the card that
/// follows. `bleed` is the padding of the content it sits in, `below` the spacing to that card.
struct ServerScreenTitle: View {
    let text: String
    let bleed: CGFloat
    let below: CGFloat
    @Environment(\.pnHeader) private var header

    var body: some View {
        Text(text)
            .font(.system(.largeTitle, design: .serif))
            .foregroundStyle(header.foreground)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
            .frame(maxWidth: .infinity, alignment: .leading)
            .pnHeaderBlock(bleed: bleed, below: below, overlapsCard: true)
    }
}

extension View {
    /// Pairs with `ServerScreenTitle`: an inline bar with an empty title view.
    func serverScreenNavigation(_ title: String) -> some View {
        navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .principal) { Text(verbatim: "").accessibilityHidden(true) } }
    }
}
