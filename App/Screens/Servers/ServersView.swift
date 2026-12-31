// SPDX-License-Identifier: MPL-2.0

import SwiftUI
import PocketNutritionCore

/// Settings › Serveurs: the three servers the app talks to, each with what it is for, its host and its state.
/// The vault comes before recognition, which depends on it. Nutrition data and recognition open their own
/// screen; the vault row opens the existing vault screen, where its address is set when it is turned on.
struct ServersView: View {
    @Environment(\.pnTheme) private var theme

    @Environment(VaultSessionGuard.self) private var sessionGuard

    @State private var isVaultLinked = ServerSettingsReading.isVaultLinked
    @State private var vaultHost = ServerSettingsReading.vaultHost
    @State private var nutritionStatus = ServerSettingsReading.nutritionStatus
    @State private var recognitionStatus = ServerSettingsReading.recognitionStatus
    @State private var showVault = false

    var body: some View {
        let t = Strings.active
        ScrollView {
            VStack(spacing: 0) {
                NavigationLink {
                    NutritionServerView()
                } label: {
                    row(
                        icon: "magnifyingglass", title: t.serversNutritionTitle, subtitle: t.serversNutritionSubtitle,
                        host: ServerSettingsReading.nutritionHost, chip: ServerStatusChip(address: nutritionStatus))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("servers-nutrition")

                Divider().padding(.leading, 60)

                Button {
                    showVault = true
                } label: {
                    row(icon: "lock", title: t.vaultTitle, subtitle: t.serversVaultSubtitle, host: vaultHost, chip: vaultChip)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("servers-vault")

                Divider().padding(.leading, 60)

                NavigationLink {
                    RecognitionServerView()
                } label: {
                    row(
                        icon: "camera", title: t.serversRecognitionTitle, subtitle: t.serversRecognitionSubtitle,
                        host: ServerSettingsReading.recognitionHost, chip: recognitionChip)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("servers-recognition")
            }
            .pnCard()
            .padding(20)
            .pnHeaderBand(depth: 20)
        }
        .pnScreen()
        .pnBackControl()
        .navigationTitle(t.serversTitle)
        .onAppear(perform: reload)
        .onChange(of: ServerLinkFlow.shared.revision) { _, _ in reload() }
        .sheet(isPresented: $showVault, onDismiss: reload) { VaultView().pnSheet() }
    }

    private var vaultChip: ServerStatusChip {
        let t = Strings.active
        switch vaultRowStatus(isLinked: isVaultLinked, isScreenLocked: sessionGuard.isLocked) {
        case .off: return ServerStatusChip(text: t.serversStatusVaultOff, tone: .neutral)
        case .on: return ServerStatusChip(text: t.serversStatusVaultOn, tone: .ok)
        case .locked: return ServerStatusChip(text: t.serversStatusVaultLocked, tone: .neutral, systemImage: "lock")
        }
    }

    private var recognitionChip: ServerStatusChip {
        switch recognitionRowStatus(isVaultLinked: isVaultLinked, address: recognitionStatus) {
        case .needsVault:
            return ServerStatusChip(text: Strings.active.addScreenLockedA11y, tone: .neutral, systemImage: "lock")
        case .address(let status):
            return ServerStatusChip(address: status)
        }
    }

    /// Settings can change behind this screen (a pushed screen, the vault sheet), so everything is read again
    /// whenever it shows.
    private func reload() {
        isVaultLinked = ServerSettingsReading.isVaultLinked
        vaultHost = ServerSettingsReading.vaultHost
        nutritionStatus = ServerSettingsReading.nutritionStatus
        recognitionStatus = ServerSettingsReading.recognitionStatus
    }

    private func row(icon: String, title: String, subtitle: String, host: String, chip: ServerStatusChip) -> some View {
        HStack(alignment: .center, spacing: 12) {
            VStack {
                ServerIconBadge(systemImage: icon)
                Spacer(minLength: 0)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(theme.foreground)
                Text(subtitle)
                    .font(.footnote)
                    .foregroundStyle(theme.foregroundSoft)
                    .fixedSize(horizontal: false, vertical: true)
                // Host and chip side by side, the chip under the host when the line is too short for both.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) { hostText(host); chip }
                    VStack(alignment: .leading, spacing: 4) { hostText(host); chip }
                }
                .padding(.top, 2)
            }
            Spacer(minLength: 4)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(theme.foregroundSoft)
                .accessibilityHidden(true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private func hostText(_ host: String) -> some View {
        Text(host)
            .font(.footnote.weight(.medium))
            .foregroundStyle(theme.foreground)
            .lineLimit(1)
            .truncationMode(.middle)
    }
}
