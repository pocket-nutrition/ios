// SPDX-License-Identifier: MPL-2.0

import SwiftUI
import PocketNutritionCore

/// The Mes plats tab (meal-logging topic 4, step 6): every dish saved on this phone, starred first, each
/// with its number of foods, its kcal per portion and its star, and nothing else. "+" ("Nouveau plat")
/// opens the add screen in dish mode; a dish opens its detail editor. With no dish, one line and
/// "Composer un plat".
///
/// The kcal per portion are the dish's cached API answer (`Dish.kcalPerPortion`), "—" until known; the tab
/// asks the API for any dish whose figure is unknown when it shows.
///
/// "•••" holds the shared dish file (step 7): "Exporter mes plats" writes the `.pndishes` file and opens the
/// share sheet; "Importer des plats" opens the file picker. A file opened with the app from Files, Mail or
/// AirDrop arrives through `incomingFile` and goes to the same import sheet.
struct DishesView: View {
    @Environment(\.pnTheme) private var theme
    @Environment(\.pnHeader) private var header

    @Environment(MealShortcutsStore.self) private var shortcuts

    /// A `.pndishes` file opened with the app, waiting to be imported here.
    @Binding var incomingFile: URL?
    /// Shows Aujourd'hui once a dish was added to today's meals.
    var onAddedToMeal: () -> Void = {}

    @State private var path: [UUID] = []
    @State private var filter = ""
    @State private var isComposing = false
    @State private var exported: ExportedFile?
    @State private var isPickingFile = false
    @State private var preview: DishFilePreview?
    @State private var refusal: DishFileRefusal?
    @State private var confirmation: String?

    private struct ExportedFile: Identifiable {
        let id = UUID()
        let url: URL
    }

    var body: some View {
        let t = Strings.active
        NavigationStack(path: $path) {
            Group {
                if shortcuts.dishes.isEmpty {
                    emptyState
                } else {
                    dishList
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .pnScreen()
            .navigationTitle(t.dishesTitle)
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                PnBarControls {
                    ToolbarItemGroup(placement: .primaryAction) {
                        Button {
                            isComposing = true
                        } label: {
                            Label(t.dishesNew, systemImage: "plus")
                        }
                        .accessibilityIdentifier("dishes-new")
                        .pnBarControl(icon: true)
                        fileMenu.tint(header.tint)
                    }
                }
            }
            .navigationDestination(for: UUID.self) { id in
                DishDetailView(dishId: id) {
                    path = []
                    onAddedToMeal()
                }
            }
            .fullScreenCover(isPresented: $isComposing) {
                // A new dish opens on its own screen, where its servings and kcal are.
                MealBuilderView(dish: nil) { id in path = [id] }
            }
            // Older dishes, and dishes whose foods changed, learn their kcal per portion here.
            .task(id: unknownKcalIds) { await DishNutrition.refreshUnknown(in: shortcuts) }
            .sheet(item: $exported) { file in
                DishFileShareSheet(url: file.url)
                    .presentationDetents([.medium, .large])
                    .ignoresSafeArea()
            }
            .fileImporter(isPresented: $isPickingFile, allowedContentTypes: [.pnDishes, .json]) { result in
                if case .success(let url) = result { Task { await open(url) } }
            }
            .sheet(item: $preview) { preview in
                DishFileImportSheet(preview: preview) { dishes, favourites in
                    shortcuts.importDishes(dishes, favourites: favourites)
                    self.preview = nil
                    if !dishes.isEmpty { confirm(Strings.active.dishFileImported(dishes.count)) }
                } onCancel: {
                    self.preview = nil
                }
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
                .pnSheet()
            }
            .alert(
                t.dishFileImport,
                isPresented: Binding(get: { refusal != nil }, set: { if !$0 { refusal = nil } }),
                presenting: refusal
            ) { _ in
                Button(t.rowConfirm) { refusal = nil }
            } message: { reason in
                Text(Self.message(reason))
            }
            .overlay(alignment: .bottom) { confirmationBanner }
            // Not `.task(id:)`: clearing `incomingFile` would cancel that task, and the catalogue lookups with it.
            .onChange(of: incomingFile, initial: true) { _, url in
                guard let url else { return }
                incomingFile = nil
                path = []
                Task { await open(url) }
            }
        }
    }

    // MARK: - Shared dish file

    private var fileMenu: some View {
        let t = Strings.active
        return Menu {
            Button {
                if let url = DishFileTransfer.writeExport(from: shortcuts) { exported = ExportedFile(url: url) }
            } label: {
                Label(t.dishFileExport, systemImage: "square.and.arrow.up")
            }
            .disabled(!shortcuts.hasExportableContent)
            .accessibilityIdentifier("dishes-export")
            Button {
                isPickingFile = true
            } label: {
                Label(t.dishFileImport, systemImage: "square.and.arrow.down")
            }
            .accessibilityIdentifier("dishes-import")
        } label: {
            // The bar draws a label's icon alone, without the shape: the app's shape takes an image.
            if header.hasOpaqueControls {
                Image(systemName: "ellipsis").pnBarMenuLabel().accessibilityLabel(t.dishesMenuA11y)
            } else {
                Label(t.dishesMenuA11y, systemImage: "ellipsis")
            }
        }
        .accessibilityIdentifier("dishes-menu")
    }

    /// Reads a picked or opened file and shows the import sheet, or the reason it is refused.
    private func open(_ url: URL) async {
        guard let data = DishFileTransfer.read(url) else {
            refusal = .invalid
            return
        }
        let prepared = await DishFileTransfer.prepare(data, fileName: url.lastPathComponent, store: shortcuts)
        // A lookup cut short says nothing about the catalogue: show nothing rather than a wrong sheet.
        guard !Task.isCancelled else { return }
        switch prepared {
        case .success(let ready): preview = ready
        case .failure(let reason): refusal = reason
        }
    }

    private static func message(_ reason: DishFileRefusal) -> String {
        let t = Strings.active
        switch reason {
        case .newerVersion: return t.dishFileErrorNewer
        case .invalid: return t.dishFileErrorInvalid
        case .empty: return t.dishFileErrorEmpty
        }
    }

    /// "2 plats importés", shown for a few seconds and read out by VoiceOver.
    private func confirm(_ text: String) {
        confirmation = text
        UIAccessibility.post(notification: .announcement, argument: text)
        Task {
            try? await Task.sleep(for: .seconds(3))
            if confirmation == text { confirmation = nil }
        }
    }

    @ViewBuilder
    private var confirmationBanner: some View {
        if let confirmation {
            Text(confirmation)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(theme.inverseForeground)
                .padding(.horizontal, 18).padding(.vertical, 12)
                .background(PnColor.surfaceInverse, in: Capsule())
                .padding(.bottom, 16)
                .transition(.opacity)
                .accessibilityIdentifier("dish-import-done")
        }
    }

    private var unknownKcalIds: [UUID] {
        shortcuts.dishes.filter { $0.kcalPerPortion == nil }.map(\.id)
    }

    // MARK: - Empty

    private var emptyState: some View {
        let t = Strings.active
        return VStack(spacing: 20) {
            Image(systemName: "fork.knife")
                .font(.system(size: 30, weight: .regular))
                .foregroundStyle(theme.onPlumSoft)
                .frame(width: 88, height: 88)
                .background(theme.plumSoft, in: Circle())
                .accessibilityHidden(true)
            Text(t.dishesEmptyTitle)
                .font(.title3)
                .fontDesign(.serif)
                .foregroundStyle(theme.foreground)
                .multilineTextAlignment(.center)
            Button(t.dishesEmptyAction) { isComposing = true }
                .buttonStyle(PrimaryButtonStyle())
                .frame(maxWidth: 220)
                .accessibilityIdentifier("dishes-compose")
        }
        .padding(24)
        .pnFittingPage()
    }

    // MARK: - List

    private var shownDishes: [Dish] {
        let ordered = shortcuts.dishesByRelevance
        let text = filter.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return ordered }
        return ordered.filter { dishNameMatches(name: $0.name, query: text) }
    }

    private var dishList: some View {
        let dishes = shownDishes
        return ScrollView {
            if dishes.isEmpty {
                // A filter that matches nothing says so, rather than drawing an empty card.
                Text(Strings.active.searchNoResults)
                    .font(.subheadline)
                    .foregroundStyle(theme.foregroundSoft)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
                    .pnHeaderBand(overlapsCard: false)
            } else {
                dishCard(dishes)
            }
        }
        .searchable(
            text: $filter, placement: .navigationBarDrawer(displayMode: .always),
            prompt: Strings.active.dishesFilterPlaceholder)
    }

    private func dishCard(_ dishes: [Dish]) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(dishes.enumerated()), id: \.element.id) { index, dish in
                if index > 0 { Divider().overlay(theme.hairline).padding(.leading, 70) }
                DishListRow(
                    dish: dish,
                    isStarred: shortcuts.isFavourite(MealShortcutsStore.dishKey(dish.id)),
                    onOpen: { path.append(dish.id) },
                    onStar: { shortcuts.toggleFavourite(dish: dish.id) })
            }
        }
        .pnCard()
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 24)
        .pnHeaderBand(depth: 8)
    }
}

/// A row of Mes plats: the dish glyph, the name and number of foods, the kcal per portion, the star. The
/// row opens the dish; the star is its own button.
struct DishListRow: View {
    @Environment(\.pnTheme) private var theme
    let dish: Dish
    let isStarred: Bool
    let onOpen: () -> Void
    let onStar: () -> Void

    var body: some View {
        let t = Strings.active
        HStack(spacing: 12) {
            Button(action: onOpen) {
                HStack(spacing: 12) {
                    Image(systemName: "fork.knife")
                        .font(.body)
                        .foregroundStyle(theme.onPlumSoft)
                        .frame(width: 44, height: 44)
                        .background(theme.plumSoft, in: RoundedRectangle(cornerRadius: 8))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(dish.name)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(theme.foreground)
                            .lineLimit(2)
                        Text(t.dishesIngredients(dish.items.count))
                            .font(.caption)
                            .foregroundStyle(theme.foregroundSoft)
                    }
                    Spacer(minLength: 8)
                    DishKcalFigure(portionKcal: dish.portionKcal)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("dish-row")

            Button(action: onStar) {
                Image(systemName: isStarred ? "star.fill" : "star")
                    .font(.body)
                    .foregroundStyle(isStarred ? PnColor.brandCarrot : theme.foregroundSoft)
                    .frame(width: 36, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isStarred ? t.addScreenFavouriteRemove : t.addScreenFavouriteAdd)
            .accessibilityValue(dish.name)
        }
        .padding(.leading, 14)
        .padding(.trailing, 8)
        .frame(minHeight: AddRow.height)
    }
}

/// "357 kcal" over "la portion" ("≥ 357 kcal" when a food has no known energy), or "—" while the dish's kcal per portion is unknown. VoiceOver reads
/// "357 kcal la portion", and nothing while unknown.
struct DishKcalFigure: View {
    @Environment(\.pnTheme) private var theme
    let portionKcal: NutrientSum

    var body: some View {
        let t = Strings.active
        let lang = LanguageSettings.shared.effective
        VStack(alignment: .trailing, spacing: 1) {
            Text(figures: formatKcal(portionKcal.rounded, lang: lang, minimum: portionKcal.minimum))
                .font(.subheadline.weight(.medium))
                .foregroundStyle(portionKcal.total == nil ? theme.foregroundSoft : theme.foreground)
                .monospacedDigit()
            Text(t.dishesPerPortion)
                .font(.caption)
                .foregroundStyle(theme.foregroundSoft)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            "\(formatWhole(portionKcal.rounded, lang: lang, minimum: portionKcal.minimum)) \(t.dishesKcalPerPortion)")
        .accessibilityHidden(portionKcal.total == nil)
    }
}
