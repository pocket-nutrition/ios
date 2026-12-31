// SPDX-License-Identifier: MPL-2.0

import SwiftUI
import PocketNutritionStrings

/// The themes of `PnTheme.all`, in that order, under their own names: a tap applies one at once, and it is
/// kept on this device. The one place that names a theme, for its label.
struct ThemeList: View {

    var body: some View {
        let listed = PnTheme.all.compactMap { theme in Self.name(of: theme).map { (theme: theme, name: $0) } }
        VStack(spacing: 0) {
            ForEach(Array(listed.enumerated()), id: \.element.theme.id) { index, entry in
                if index > 0 { Divider() }
                ChoiceRow(
                    name: entry.name, isSelected: ThemeSettings.shared.current == entry.theme,
                    identifier: "theme-\(entry.theme.id)"
                ) {
                    EmptyView()
                } action: {
                    ThemeSettings.shared.choose(entry.theme)
                }
            }
        }
    }

    /// A theme's name, by its id. A theme this build has no name for is not listed.
    private static func name(of theme: PnTheme) -> String? {
        let t = Strings.active
        switch theme.id {
        case PnTheme.whiteGreen.id: return t.settingsThemeWhiteGreen
        case PnTheme.cream.id: return t.settingsThemeCream
        case PnTheme.dark.id: return t.settingsThemeDark
        default: return nil
        }
    }
}
