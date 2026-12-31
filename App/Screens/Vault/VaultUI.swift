// SPDX-License-Identifier: MPL-2.0

import PocketNutritionVault
import SwiftUI
import UIKit

/// The card every vault screen is made of: a green title over its content.
struct VaultCard<Content: View>: View {
    @Environment(\.pnTheme) private var theme
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(theme.tint)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .pnCard()
    }
}

struct VaultParagraph: View {
    @Environment(\.pnTheme) private var theme
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(.footnote)
            .foregroundStyle(theme.foregroundSoft)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct VaultErrorText: View {
    @Environment(\.pnTheme) private var theme
    let error: VaultAccountError?

    var body: some View {
        if let message = error?.message {
            Text(message)
                .font(.footnote)
                .foregroundStyle(theme.danger)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// A row that opens another screen, like a settings row.
struct VaultRow: View {
    @Environment(\.pnTheme) private var theme
    let title: String
    var systemImage: String = "chevron.right"

    var body: some View {
        HStack {
            Text(title).font(.footnote.weight(.medium)).foregroundStyle(theme.foreground)
            Spacer()
            Image(systemName: systemImage).font(.footnote).foregroundStyle(theme.foregroundSoft)
        }
        .contentShape(Rectangle())
        .padding(.vertical, 6)
    }
}

/// A choice in a vault card, drawn like Android's: the label, then the value in green with its chevrons;
/// tapping the row lists the choices.
///
/// Not a menu `Picker` in a `LabeledContent`: on a 375 pt phone its value wrapped inside a button one line
/// high and was written over the next row ("Au redémarrage de l’app" over "Verrouiller").
/// Here the two sit side by side when both fit on one line, and the value goes under the label when not.
struct VaultMenuPicker<Value: Hashable>: View {
    @Environment(\.pnTheme) private var theme
    let label: String
    @Binding var selection: Value
    let options: [Value]
    let text: (Value) -> String

    var body: some View {
        Menu {
            Picker(label, selection: $selection) {
                ForEach(options, id: \.self) { Text(text($0)).tag($0) }
            }
        } label: {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    labelText.lineLimit(1)
                    Spacer(minLength: 0)
                    valueText.lineLimit(1)
                }
                VStack(alignment: .leading, spacing: 2) {
                    labelText.fixedSize(horizontal: false, vertical: true)
                    valueText.fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .font(.footnote)
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .tint(theme.tint)
        .accessibilityLabel(label)
        .accessibilityValue(text(selection))
    }

    private var labelText: some View {
        Text(label).foregroundStyle(theme.foreground)
    }

    private var valueText: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(text(selection)).fontWeight(.medium)
            Image(systemName: "chevron.up.chevron.down").imageScale(.small)
        }
        .foregroundStyle(theme.tint)
    }
}

/// A secret on the clipboard is readable by anything that reads it: keep it on this device and let it expire.
func copyVaultSecret(_ text: String) {
    UIPasteboard.general.setItems(
        [[UIPasteboard.typeAutomatic: text]],
        options: [.localOnly: true, .expirationDate: Date().addingTimeInterval(120)])
}

extension VaultAccountError {
    /// What every vault screen says about a failure.
    @MainActor var message: String {
        let t = Strings.active
        switch self {
        case .invalidServerURL: return t.vaultErrInvalidServer
        case .notAVault: return t.vaultErrNotAVault
        case .offline: return t.vaultErrOffline
        case .invalidUsername: return t.vaultErrInvalidUsername
        case .passphraseTooShort: return t.vaultErrPassphraseShort
        case .passphraseMismatch: return t.vaultErrPassphraseMismatch
        case .usernameTaken: return t.vaultErrUsernameTaken
        case .registrationClosed: return t.vaultErrRegistrationClosed
        case .invalidCredentials: return t.vaultErrInvalidCredentials
        case .tooManyAttempts(let seconds): return t.vaultTooManyAttempts(retryAfterSeconds: seconds)
        case .unsafeKdf: return t.vaultErrUnsafeKdf
        case .keyringUnreadable: return t.vaultErrKeyring
        case .invalidTwoFactor: return t.vaultErrInvalidTwoFactor
        case .twoFactorRequired: return t.vaultErrTwoFactorRequired
        case .keyringConflict: return t.vaultErrKeyringConflict
        case .noPassphrase: return t.vaultErrNoPassphrase
        case .twoFactorStateChanged: return t.vaultErrTwoFactorChanged
        case .deviceRevoked: return t.vaultErrDeviceRevoked
        case .serverError: return t.vaultErrServer
        case .keychain: return t.vaultErrKeychain
        case .crypto: return t.vaultErrCrypto
        }
    }
}
