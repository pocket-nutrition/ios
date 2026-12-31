// SPDX-License-Identifier: MPL-2.0

import SwiftUI
import PocketNutritionCore

/// The app's four tabs (meal-logging topic 5): Aujourd'hui, Journal, Mes plats, Réglages. Each tab has its
/// own navigation stack; the meal builder still opens full screen over the tab bar.
///
/// The selected tab is not restored across launches: the app always opens on Aujourd'hui. Left on Aujourd'hui or
/// the Journal for `longAbsenceSeconds` in the background, it comes back on Aujourd'hui's top too (`returnsToToday`).
struct RootTabView: View {

    @State private var selection: AppTab = .home
    @Environment(\.scenePhase) private var scenePhase
    // Handed, with the theme, to the vault screen a server link opens, which shows in a window of its own.
    @Environment(JournalSyncCoordinator.self) private var journalSync
    @Environment(JournalStore.self) private var journal
    @Environment(VaultSessionGuard.self) private var sessionGuard
    /// When the app last went to the background; nil while it is in front.
    @State private var leftAt: Date?
    /// Bumped on a return after a long absence: both day tabs are built afresh, which pops their meal pages
    /// and closes their sheets and the add screen (its foods are already saved, as it saves as it goes).
    @State private var dayTabsGeneration = 0
    /// A `.pndishes` file opened with the app (Files, Mail, AirDrop): Mes plats imports it.
    @State private var incomingDishFile: URL?

    var body: some View {
        let t = Strings.active
        let theme = ThemeSettings.shared.current
        TabView(selection: $selection) {
            JournalView(scope: .today)
                .id("today-\(dayTabsGeneration)")
                .tabItem { Label(t.tabsToday, systemImage: "sun.max") }
                .tag(AppTab.today)
            JournalView(scope: .all)
                .id("journal-\(dayTabsGeneration)")
                .tabItem { Label(t.tabsJournal, systemImage: "book") }
                .tag(AppTab.journal)
            // A dish added to a meal from its detail lands on Aujourd'hui, where it now shows.
            DishesView(incomingFile: $incomingDishFile) { selection = .today }
                .tabItem { Label(t.tabsDishes, systemImage: "fork.knife") }
                .tag(AppTab.dishes)
            SettingsView()
                .tabItem { Label(t.tabsSettings, systemImage: "slider.horizontal.3") }
                .tag(AppTab.settings)
        }
        .tint(theme.tint)
        .environment(\.pnTheme, theme)
        // A change of theme builds the tabs afresh: a navigation bar keeps the title style it was built with.
        // The selected tab is kept, as its state lives above.
        .id(theme.id)
        // The appearance is the theme's, never the phone's: light from the first frame (`UIUserInterfaceStyle`
        // in Info.plist), and dark once a dark theme is read, so that the keyboard, the menus, the alerts and
        // the bars follow the screens. Under a light header the status bar is pinned too, dark. Under a dark
        // one `StatusBar` pins it light.
        .preferredColorScheme(theme.isDark ? .dark : theme.isHeaderDark ? nil : .light)
        .onChange(of: theme.isHeaderDark, initial: true) { _, isDark in
            StatusBar.shared.isOverDarkHeader = isDark
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .background:
                leftAt = Date()
            case .active:
                if returnsToToday(leftAt: leftAt, now: Date(), tab: selection) {
                    selection = .today
                    dayTabsGeneration += 1
                }
                leftAt = nil
            default:
                break
            }
        }
        .onOpenURL { url in
            // The app's own links first: they are never a dish file.
            if isPocketNutritionLink(url.absoluteString) {
                ServerLinkFlow.shared.open(url.absoluteString) {
                    AnyView(
                        VaultView().environment(journalSync).environment(journal).environment(sessionGuard)
                            .environment(\.pnTheme, ThemeSettings.shared.current)
                            .pnSheet())
                }
                return
            }
            guard url.isFileURL else { return }
            selection = .dishes
            incomingDishFile = url
        }
    }
}
