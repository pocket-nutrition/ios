// SPDX-License-Identifier: MPL-2.0

import SwiftUI
import PocketNutritionCore

/// Language, the theme, the vault, targets and the servers — the knobs a user comes back to, split out of `AboutView`
/// so that About and Settings are two distinct destinations instead of one screen that mixed
/// licence/attribution obligations with things a user actually comes back to change.
///
/// The Réglages tab (`RootTabView`). About is its last row, pushed rather than presented: both used to
/// be sheets behind the journal's "⋯" menu.
struct SettingsView: View {
    @Environment(\.pnTheme) private var theme

    @Environment(\.pnHeader) private var header
    @State private var showVault = false

    /// The Serveurs card's first line, read again whenever Settings shows (a server may have changed below).
    @State private var serversSummary = ServerSettingsReading.summaryStatus

    @AppStorage(TargetsFeature.defaultsKey) private var isTargetsEnabled = TargetsFeature.defaultEnabled

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    languageSection
                    themeSection
                    nutrientsShownRow
                    vaultSection
                    targetsSection
                    serversCard
                    aboutRow
                }
                .padding(20)
                .pnHeaderBand(depth: 20)
            }
            .pnScreen()
            .navigationTitle(Strings.active.settingsTitle)
            // The one page whose bar holds nothing.
            .toolbar { if header.isBand { PnBarAnchor() } }
            .onAppear { serversSummary = ServerSettingsReading.summaryStatus }
            .onChange(of: ServerLinkFlow.shared.revision) { _, _ in serversSummary = ServerSettingsReading.summaryStatus }
        }
    }

    /// Nutriments affichés: which nutrients the day card shows, and in which order.
    private var nutrientsShownRow: some View {
        navigationRow(Strings.active.nutrientsShownTitle, systemImage: "checklist") { NutrientsShownView() }
            .accessibilityIdentifier("settings-nutrients-shown")
    }

    /// Licence, sources and privacy: one row, as the last thing on the screen.
    private var aboutRow: some View {
        navigationRow(Strings.active.aboutTitle, systemImage: "info.circle") { AboutView() }
            .accessibilityIdentifier("settings-about")
    }

    private func navigationRow<Destination: View>(
        _ title: String, systemImage: String, @ViewBuilder destination: () -> Destination
    ) -> some View {
        NavigationLink {
            destination()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: systemImage)
                    .foregroundStyle(theme.tint)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(theme.tint)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(theme.foregroundSoft)
                    .accessibilityHidden(true)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .pnCard()
        }
        .buttonStyle(.plain)
    }

    // MARK: - Sections

    /// An every-user setting, which is why it comes first.
    private var languageSection: some View {
        section(Strings.active.aboutLanguageTitle) { LanguageList() }
    }

    /// How the app looks, on this device only.
    private var themeSection: some View {
        section(Strings.active.settingsThemeTitle) { ThemeList() }
    }

    /// Daily targets, behind its preview switch. Off: nothing of the feature shows and nothing is fetched.
    private var targetsSection: some View {
        let t = Strings.active
        return section(t.targetsDailyTitle) {
            Toggle(t.targetsPreviewToggle, isOn: $isTargetsEnabled)
                .font(.subheadline)
                .tint(PnColor.brandLeaf)
                .accessibilityIdentifier("targets-preview-toggle")
            paragraph(t.targetsPreviewBody)
            if isTargetsEnabled {
                NavigationLink {
                    TargetsSettingsView()
                } label: {
                    Text(t.targetsDailyTitle)
                }
                .buttonStyle(PrimaryButtonStyle())
                .accessibilityIdentifier("targets-open")
            }
        }
    }

    /// Serveurs: one card for the three servers the app talks to, saying whether they are all the official
    /// ones and what they are for. Their addresses and states are one level down (`ServersView`).
    private var serversCard: some View {
        let t = Strings.active
        return NavigationLink {
            ServersView()
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 12) {
                    ServerIconBadge(systemImage: "server.rack")
                    Text(t.serversTitle)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(theme.foreground)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(theme.foregroundSoft)
                        .accessibilityHidden(true)
                }
                Text(serversSummary == .official ? t.serversSummaryOfficial : t.serversSummaryCustom)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(theme.foreground)
                    .fixedSize(horizontal: false, vertical: true)
                Text(t.serversSummaryWhat)
                    .font(.footnote)
                    .foregroundStyle(theme.foregroundSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .multilineTextAlignment(.leading)
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .pnCard()
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("settings-servers")
    }

    /// Entry point to the cloud vault: its own screen, since it is an account flow and not a single field.
    /// It sits above the Serveurs card: the one account feature, and the one that unlocks voice and photo.
    private var vaultSection: some View {
        let t = Strings.active
        return section(t.vaultTitle) {
            paragraph(t.vaultIntro)
            Button(t.vaultOpen) { showVault = true }
                .buttonStyle(PrimaryButtonStyle())
        }
        .sheet(isPresented: $showVault) { VaultView().pnSheet() }
    }

    // MARK: - Building blocks

    private func section(
        _ title: String,
        @ViewBuilder _ content: () -> some View
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(theme.tint)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .pnCard()
    }

    private func paragraph(_ text: String) -> some View {
        Text(text)
            .font(.footnote)
            .foregroundStyle(theme.foregroundSoft)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
