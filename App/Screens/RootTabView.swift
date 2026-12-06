// SPDX-License-Identifier: MPL-2.0

import SwiftUI
import PocketNutritionCore

/// The app's four tabs (meal-logging topic 5): Aujourd'hui, Journal, Mes plats, Réglages. Each tab has its
/// own navigation stack; the meal builder still opens full screen over the tab bar.
///
/// The selected tab is not restored across launches: the app always opens on Aujourd'hui.
struct RootTabView: View {

    @State private var selection: AppTab = .home
    /// A `.pndishes` file opened with the app (Files, Mail, AirDrop): Mes plats imports it.
    @State private var incomingDishFile: URL?

    var body: some View {
        let t = Strings.active
        TabView(selection: $selection) {
            JournalView(scope: .today)
                .tabItem { Label(t.tabToday, systemImage: "sun.max") }
                .tag(AppTab.today)
            JournalView(scope: .all)
                .tabItem { Label(t.tabJournal, systemImage: "book") }
                .tag(AppTab.journal)
            // A dish added to a meal from its detail lands on Aujourd'hui, where it now shows.
            DishesView(incomingFile: $incomingDishFile) { selection = .today }
                .tabItem { Label(t.tabDishes, systemImage: "fork.knife") }
                .tag(AppTab.dishes)
            SettingsView()
                .tabItem { Label(t.tabSettings, systemImage: "slider.horizontal.3") }
                .tag(AppTab.settings)
        }
        .tint(PnColor.brandLeafDeep)
        .onOpenURL { url in
            guard url.isFileURL else { return }
            selection = .dishes
            incomingDishFile = url
        }
    }
}
