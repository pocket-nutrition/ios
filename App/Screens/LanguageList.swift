// SPDX-License-Identifier: MPL-2.0

import SwiftUI
import PocketNutritionMessages
import PocketNutritionStrings

/// Automatic, then every language of the copy deck under its own name: a language added to the deck shows
/// here with no change to the app. One that is not fully translated carries a beta badge.
struct LanguageList: View {

    private var chosen: String? { LanguageSettings.shared.override }

    /// A stored choice this build no longer has counts as Automatic, as it does for the texts.
    private var selected: String? { chosen.flatMap { MessageCatalog.shipped.language($0)?.code } }

    var body: some View {
        VStack(spacing: 0) {
            row(name: Strings.active.aboutLanguageAuto, code: nil, isBeta: false)
            ForEach(MessageCatalog.shipped.languages, id: \.code) { language in
                Divider()
                row(name: language.name, code: language.code, isBeta: !language.isComplete)
            }
        }
    }

    private func row(name: String, code: String?, isBeta: Bool) -> some View {
        ChoiceRow(
            name: name, hint: isBeta ? Strings.active.languageBetaHint : nil, isSelected: selected == code,
            identifier: "language-\(code ?? "auto")"
        ) {
            if isBeta { BetaBadge() }
        } action: {
            LanguageSettings.shared.setOverride(code)
        }
    }
}

/// One choice of a list in Settings where a single one is taken: its name, a tick on the chosen one. A tap
/// takes it at once. Language and Theme are both made of it.
struct ChoiceRow<Badge: View>: View {
    @Environment(\.pnTheme) private var theme

    let name: String
    /// A line under the name.
    var hint: String?
    let isSelected: Bool
    let identifier: String
    /// Beside the name.
    @ViewBuilder var badge: () -> Badge
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 8) {
                        Text(name).font(.subheadline).foregroundStyle(theme.foreground)
                        badge()
                    }
                    if let hint {
                        Text(hint)
                            .font(.caption)
                            .foregroundStyle(theme.foregroundSoft)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .multilineTextAlignment(.leading)
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(theme.tint)
                        .accessibilityHidden(true)
                }
            }
            .padding(.vertical, 6)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier(identifier)
    }
}

/// "Beta", next to a language that is not fully translated.
private struct BetaBadge: View {
    @Environment(\.pnTheme) private var theme
    var body: some View {
        Text(Strings.active.languageBeta)
            .font(.caption2.weight(.medium))
            .padding(.horizontal, 6).padding(.vertical, 2)
            .background(theme.seaSoft)
            .foregroundStyle(theme.onSeaSoft)
            .clipShape(Capsule())
    }
}
