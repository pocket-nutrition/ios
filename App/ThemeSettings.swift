// SPDX-License-Identifier: MPL-2.0

import Observation
import SwiftUI

/// The app's theme: one of `PnTheme.all`, chosen in the "Theme" section of Settings and kept on this device
/// only, under `PnTheme.storageKey`. Nothing stored, or an id this build does not have, is `PnTheme.default`.
///
/// A class for the reason `LanguageSettings` is one: the theme is read at the root of the view tree, and
/// `@Observable` is what redraws the screens the moment `choose` is called.
@MainActor
@Observable
final class ThemeSettings {

    static let shared = ThemeSettings()

    private(set) var current: PnTheme

    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        current = PnTheme.byId(defaults.string(forKey: PnTheme.storageKey))
    }

    /// Applies `theme` at once and keeps it for the next launches.
    func choose(_ theme: PnTheme) {
        guard theme != current else { return }
        defaults.set(theme.id, forKey: PnTheme.storageKey)
        // Before the screens redraw: a navigation bar reads its title style when it is built.
        NavigationBarStyle.apply(theme)
        current = theme
    }
}

/// The navigation bars' title styles, written into `UIAppearance`: it only reaches the bars built after the
/// call, so a change of theme builds the tabs afresh (`RootTabView`).
///
/// SwiftUI's own bar colour scheme is not used for this: on iOS 26 it drops the large title's font and colour.
@MainActor
enum NavigationBarStyle {

    /// Every large title in the serif (New York, decision 9), as Aujourd'hui's was drawn by hand: the system
    /// bar then swaps it for its small sans title once the page scrolls, on all four tabs alike.
    static var largeTitleFont: UIFont {
        let base = UIFont.preferredFont(forTextStyle: .largeTitle)
        return base.fontDescriptor.withDesign(.serif).map { UIFont(descriptor: $0, size: 0) } ?? base
    }

    static func apply(_ theme: PnTheme) {
        let serif = largeTitleFont

        // The header's colours are for the bars of the tabs' pages. A bar anywhere else keeps ink, unless
        // its screen says it stands on the band too (`pnSheetBar`).
        UINavigationBar.appearance().largeTitleTextAttributes = [
            .font: serif, .foregroundColor: UIColor(theme.foreground),
        ]

        // Where the header is no band, the small title and the buttons are left to the system.
        let pages = UINavigationBar.appearance(whenContainedInInstancesOf: [UITabBarController.self])
        let header = PnHeader(theme: theme)
        pages.largeTitleTextAttributes = [.font: serif, .foregroundColor: UIColor(header.foreground)]
        pages.titleTextAttributes = header.isBand ? [.foregroundColor: UIColor(header.foreground)] : nil
        pages.tintColor = header.isBand ? UIColor(header.tint) : nil

        // The system's search field in a page's bar takes its fill from what is behind it, and its text from
        // the light or dark appearance: on a dark band the text follows the band.
        let search = UISearchBar.appearance(whenContainedInInstancesOf: [UITabBarController.self])
        search.overrideUserInterfaceStyle = header.isBand && header.isDark ? .dark : .unspecified
    }
}
