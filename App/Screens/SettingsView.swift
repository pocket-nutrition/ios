// SPDX-License-Identifier: MPL-2.0

import SwiftUI
import PocketNutritionCore

/// Language, the vault, targets and the servers — the knobs a user comes back to, split out of `AboutView`
/// so that About and Settings are two distinct destinations instead of one screen that mixed
/// licence/attribution obligations with things a user actually comes back to change.
///
/// The Réglages tab (`RootTabView`). About is its last row, pushed rather than presented: both used to
/// be sheets behind the journal's "⋯" menu.
struct SettingsView: View {

    @State private var showVault = false

    /// `nil` selects "Automatique"/"Automatic" — see `LanguageSettings.override`.
    @State private var languageSelection: String? = LanguageSettings.shared.override

    /// The Serveurs card's first line, read again whenever Settings shows (a server may have changed below).
    @State private var serversSummary = ServerSettingsReading.summaryStatus

    @AppStorage(TargetsFeature.defaultsKey) private var isTargetsEnabled = TargetsFeature.defaultEnabled

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    languageSection
                    nutrientsShownRow
                    vaultSection
                    targetsSection
                    serversCard
                    aboutRow
                }
                .padding(20)
            }
            .background(PnColor.surfacePaper)
            .navigationTitle(Strings.active.settingsTitle)
            .onAppear { serversSummary = ServerSettingsReading.summaryStatus }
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
                    .foregroundStyle(PnColor.brandLeafDeep)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(PnColor.brandLeafDeep)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(PnColor.inkSoft)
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

    /// Automatique/Français/English — an every-user setting, which is why it comes first.
    private var languageSection: some View {
        section(Strings.active.aboutLanguageTitle) {
            Picker(Strings.active.aboutLanguageTitle, selection: $languageSelection) {
                Text(Strings.active.aboutLanguageAuto).tag(String?.none)
                Text(Strings.active.aboutLanguageFr).tag(Optional("fr"))
                Text(Strings.active.aboutLanguageEn).tag(Optional("en"))
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .onChange(of: languageSelection) { _, newValue in
                LanguageSettings.shared.setOverride(newValue)
            }
        }
    }

    /// Daily targets, behind its preview switch. Off: nothing of the feature shows and nothing is fetched.
    private var targetsSection: some View {
        let t = Strings.active
        return section(t.targetsTitle) {
            Toggle(t.targetsPreviewToggle, isOn: $isTargetsEnabled)
                .font(.subheadline)
                .tint(PnColor.brandLeaf)
                .accessibilityIdentifier("targets-preview-toggle")
            paragraph(t.targetsPreviewBody)
            if isTargetsEnabled {
                NavigationLink {
                    TargetsSettingsView()
                } label: {
                    Text(t.targetsTitle)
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
                        .foregroundStyle(PnColor.inkDefault)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(PnColor.inkSoft)
                        .accessibilityHidden(true)
                }
                Text(serversSummary == .official ? t.serversSummaryOfficial : t.serversSummaryCustom)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(PnColor.inkDefault)
                    .fixedSize(horizontal: false, vertical: true)
                Text(t.serversSummaryWhat)
                    .font(.footnote)
                    .foregroundStyle(PnColor.inkSoft)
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
        .sheet(isPresented: $showVault) { VaultView() }
    }

    // MARK: - Building blocks

    private func section(
        _ title: String,
        @ViewBuilder _ content: () -> some View
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(PnColor.brandLeafDeep)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .pnCard()
    }

    private func paragraph(_ text: String) -> some View {
        Text(text)
            .font(.footnote)
            .foregroundStyle(PnColor.inkSoft)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
