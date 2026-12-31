// SPDX-License-Identifier: MPL-2.0

import PhotosUI
import SwiftUI
import PocketNutritionCore
import PocketNutritionVault

/// The add screen (meal-logging topic 3): add foods to one slot of one day, each saved at
/// once.
///
/// Top to bottom: the title "Déjeuner ⌄" (the slot), the search field, then
/// - with the field empty, the three capture tiles (Code-barres · Photo · Dicter) and the tabs Récents ·
///   Favoris · Mes plats, all data on the phone;
/// - while typing, the pills Tout · Aliments · Vendu en magasin · Mes plats with their counts; under Tout,
///   "Sur ce téléphone" on top, then the foods, then two products and "Voir les N produits ›".
/// Every row has a ★ and a "+" that saves the food into the slot at once with its usual portion; a ticked row
/// opens the food's sheet. At the bottom, the slot itself, live (`+SlotTray`): the last add with "Annuler" and
/// its portion (`AddStripView`), what the slot holds now, its total, and pulled up, the same rows
/// as Aujourd'hui and the Journal. Nothing waits for a save, so the top-left button only closes.
///
/// Dish mode (meal-logging step 6, composing a dish in Mes plats) is a draft instead: the foods gather in a
/// tray (`+DishTray`, `+Totals`) until "Enregistrer le plat", and "Annuler" asks before dropping them.
///
/// The screen is split by concern, each file an extension of this view over the same state:
/// `+Search` (the field, the search and adding), `+Lists` (tabs, pills, sections), `+Capture` (tiles,
/// dictation, photo, barcode), `+SlotTray` (the live slot), `+DishTray` and `+Totals` (dish mode). Dicter opens
/// `DictationPanel` over the whole screen while it records.
struct MealBuilderView: View {

    @Environment(JournalStore.self) var store
    @Environment(SlotFoodEditor.self) var editor
    @Environment(RecognitionEntryStore.self) var recognitionStore
    @Environment(RecognitionCoordinator.self) var recognition
    @Environment(MealShortcutsStore.self) var shortcuts
    @Environment(\.dismiss) var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @Environment(\.pnTheme) var theme
    @Environment(\.pnGround) var ground
    @Environment(\.pnHeader) var header

    /// The slot's day (meal mode): a slot's "+" in the Journal carries the day it shows.
    let day: Date
    /// A dictation or photo opened from Aujourd'hui or the Journal: its foods are looked up as the screen opens
    /// (`+Review`).
    let sourceCapture: RecognitionEntry?
    /// A slot of a day, or a dish (meal-logging step 6, "dish mode").
    let mode: AddScreenMode
    /// Called with the dish once dish mode has saved it.
    var onDishSaved: ((UUID) -> Void)?

    // MARK: Search

    @State var query = ""
    /// The catalogue's answer for `searchedQuery`, deduplicated (`deduplicateByLabel`).
    @State var suggestions: [IngredientSuggestion] = []
    @State var searchedQuery = ""
    /// The `limit` `suggestions` were asked with: Vendu en magasin asks again with a larger one.
    @State var searchedLimit = 0
    @State var isSearching = false
    @State var searchError: String?
    @State var searchTask: Task<Void, Never>?
    @State var pill: SearchPill = .all
    @State var emptyTab: EmptyTab = .recents
    @FocusState var isQueryFocused: Bool

    enum EmptyTab: Hashable { case recents, favourites, dishes }

    // MARK: Slot

    @State var slot: MealSlot
    @State var tray = MealTray()
    /// Recipes added from a result's "+": a recipe unpacks into its components, so its tick cannot be read
    /// from the ingredient ids.
    @State var addedRecipeIds: Set<String> = []
    /// Dishes added from Mes plats, for their tick.
    @State var appliedDishIds: Set<UUID> = []
    @State var isSavingSlotDish = false
    @State var isQuickAdding = false
    /// The last add, shown at the top of the slot bar until the next add or a new search, and the
    /// patch its "Annuler" takes back.
    @State var strip = AddStrip()
    @State var lastAddPatch: JournalPatch?
    /// The recipe and dish ticks before the last add, put back by its "Annuler".
    @State var ticksBeforeLastAdd: (recipes: Set<String>, dishes: Set<UUID>) = ([], [])
    /// The strip's weight has the keyboard: the bar keeps only the strip, on the keyboard.
    @FocusState var isStripWeightFocused: Bool

    // MARK: Dish mode

    @State var items: [MealIngredient]
    /// Whether some row's weight field has the keyboard up: the tray's total and its button step aside.
    @State var isEditingWeight = false
    @State var errorMessage: String?
    /// The server's per-item answer for the dish as it stands, recomputed automatically (`scheduleRecompute`).
    @State var results: [NutritionalProfile]?
    @State var isComputingTotals = false
    /// Guards a double save: a double tap landing before the view updates would write the dish twice.
    @State var hasSaved = false
    @State var recomputeTask: Task<Void, Never>?
    /// The last server-confirmed profile for a row, by row id, so a pure quantity change is rescaled
    /// without a request (see `scheduleRecompute`).
    @State var profileCache: [String: ProfileBaseline] = [:]
    /// Dishes applied to this dish: their rows stay ordinary rows, and the group remembers each one's saved
    /// quantity so a portion step rescales them.
    @State var dishGroups: [DishGroup] = []
    @State var expandedGroups: Set<UUID> = []
    @State var isSavingDish = false
    @State var isConfirmingDiscard = false
    /// The dish's foods as it was opened (none for a new dish): leaving with others asks first.
    @State var openedDishItems: [DishItem] = []

    // MARK: Captures

    @State var isScanningBarcode = false
    /// Dictating or photographing a meal. Of its result, the foods the app is sure of are added as soon as it is
    /// ready; the others wait under "À vérifier" (`+Review`).
    @State var dictation = DictationSession()
    /// Captures whose result this screen has taken, so one is never taken twice.
    @State var handledDictations: Set<String> = []
    @State var review = CaptureReview()
    /// The food of "À vérifier" that is open.
    @State var openReviewId: String?
    /// The food of "À vérifier" the next add replaces, while another is searched for it.
    @State var replacing: CaptureReview.Food?
    /// The open food's weight has the keyboard.
    @FocusState var isReviewWeightFocused: Bool
    @State var libraryPhoto: PhotosPickerItem?
    /// Nil until read: Photo and Dicter wear a lock while no vault account is linked.
    @State var isVaultLinked: Bool?

    /// A slot's "+", or the bar's "+" (today, the slot of the moment).
    init(slot: MealSlot, day: Date) {
        self.init(mode: .meal, slot: slot, day: day)
    }

    /// A ready capture: the meal and day it was made for.
    init(capture: RecognitionEntry) {
        let day = startOfLocalDay(capture.filedDay()) ?? Date(timeIntervalSince1970: capture.createdAt)
        self.init(mode: .meal, slot: capture.filedSlot(), day: day, capture: capture)
    }

    /// Dish mode: "Nouveau plat" (`dish` nil) or the foods of `dish`, at the quantities the dish is saved
    /// with. `openItem` opens one of its foods in the tray, as tapping it in the dish's detail asks.
    init(dish: Dish?, openItem: UUID? = nil, onDishSaved: ((UUID) -> Void)? = nil) {
        let rows = dish?.items.map { $0.row(id: $0.id.uuidString) } ?? []
        self.init(mode: .dish(dish?.id), slot: mealSlot(for: Date()), day: Date(), dishRows: rows)
        self.onDishSaved = onDishSaved
        // "Ajouter un ingrédient" opens on the search, the tray down; a tapped food opens the tray on it.
        _tray = State(initialValue: openItem.map { MealTray(isExpanded: true, openRow: $0.uuidString) } ?? MealTray())
    }

    private init(
        mode: AddScreenMode, slot: MealSlot, day: Date, capture: RecognitionEntry? = nil,
        dishRows: [MealIngredient] = []
    ) {
        self.mode = mode
        self.day = day
        sourceCapture = capture
        _slot = State(initialValue: slot)
        _items = State(initialValue: dishRows)
        _openedDishItems = State(initialValue: dishRows.map(DishItem.init(row:)))
    }

    var body: some View {
        NavigationStack {
            // The camera, library, vault and microphone presentations live with the captures (`+Capture`).
            capturePresentations(VStack(spacing: 0) {
                searchField
                dictationStatus
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        reviewContent
                        if isTyping { typingContent } else { emptyFieldContent }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 4)
                    .padding(.bottom, 24)
                }
                // `.immediately`, not `.interactively`: the latter only lets the keyboard follow a
                // drag that reaches it, so scrolling the results never closed it, and on a 375 pt phone the
                // keyboard hides most of them. Any scroll means "let me see the list".
                .scrollDismissesKeyboard(.immediately)
            }
            .pnScreen(fixedHeader: true)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { PnBarControls { toolbar } }
            .safeAreaInset(edge: .bottom) { bottomBar }
            .sheet(isPresented: $isSavingDish) {
                SaveDishSheet(items: items.map { $0.asMealItem() }) { name, servings in
                    let dish = shortcuts.saveDish(
                        name: name, servings: servings, items: dishItems, kcalTotal: answeredKcalTotal)
                    onDishSaved?(dish.id)
                    dismiss()
                }
                .pnSheet()
            }
            .sheet(isPresented: $isSavingSlotDish) {
                SaveDishSheet(items: slotFoods) { name, servings in
                    shortcuts.saveDish(
                        name: name, servings: servings, items: slotFoods.compactMap(DishItem.init(item:)),
                        kcalTotal: slotFoods.loggedKcalTotal)
                }
                .pnSheet()
            }
            .sheet(isPresented: $isQuickAdding) { QuickAddSheet { addQuickAdd($0, fromQuery: false) }.pnSheet() }
            .alert(Strings.active.addScreenDishDiscardTitle, isPresented: $isConfirmingDiscard) {
                Button(Strings.active.addScreenDishDiscardConfirm, role: .destructive) { dismiss() }
                Button(Strings.active.addScreenDishDiscardKeep, role: .cancel) {}
            } message: {
                Text(Strings.active.addScreenDishDiscardBody)
            }
            )
            // The dish's totals follow its rows. Reacting to `items` rather than calling `scheduleRecompute()`
            // from every mutation site means a later call site cannot forget it.
            .onChange(of: items) { _, rows in
                scheduleRecompute()
                tray.rowsChanged(rows.map(\.id))
            }
            // The food being replaced belongs to the meal the screen has just left.
            .onChange(of: slot) { if replacing != nil { stopReplacing() } }
            .onChange(of: slotFoods.map(\.id)) { _, ids in
                if !mode.isDish {
                    tray.rowsChanged(ids.map(\.uuidString))
                    strip.slotChanged(ids.map(\.uuidString).map { $0.lowercased() })
                }
            }
            // A row closing is not itself an `items` mutation: closing the row is the signal that the
            // person is done with it. A folding row takes its weight field away without always reporting
            // the focus it had, which would leave the total hidden.
            .onChange(of: tray.openRow) { _, newValue in
                isEditingWeight = false
                if newValue == nil { scheduleRecompute() }
            }
            // Focusing the search to look for another food answers "done with the tray?": it goes down.
            .onChange(of: isQueryFocused) { _, focused in
                if focused { tray.searchFocused() }
            }
            .onChange(of: pill) { _, newPill in refetchIfNarrow(for: newPill) }
            .onAppear {
                // An opened dish has its rows already: their total.
                scheduleRecompute()
                if let sourceCapture { takeCapture(sourceCapture.localId) }
                recognition.start()
                refreshVaultLink()
            }
            // Keyed on the vault link, which `onAppear` reads: the read waits until the screen knows whether
            // recognition is in use, and a vault linked from here counts too.
            .task(id: isVaultLinked) { await refreshServerNoticesIfDue() }
            .onDisappear { dictation.leave(store: recognitionStore, coordinator: recognition) }
            // Nobody is left to tap "Annuler": a recording stops and is kept, a held clip goes now.
            .onChange(of: scenePhase) { _, phase in
                if phase == .background { dictation.leave(store: recognitionStore, coordinator: recognition) }
            }
            .onChange(of: readyDictationIds) { _, ids in ids.forEach(takeCapture) }
        }
        // A dish with foods not saved in it cannot be swiped away: "Annuler" asks first. Nor can a recording:
        // it ends with a button of its panel.
        .interactiveDismissDisabled(hasUnsavedDish || dictation.recorder.isRecording)
        // Over the whole screen, bar included, as the mockup's pulled-up tray dims everything above it.
        .overlay {
            if tray.isExpanded && mode.isDish && MealTray.isShown(rowCount: trayRowCount) {
                expandedTray
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeOut(duration: 0.25), value: tray.isExpanded)
        .overlay { dictationPanel }
        .animation(.easeOut(duration: 0.25), value: dictation.recorder.isRecording)
    }

    var isTyping: Bool { !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    /// The rows the tray holds: the slot's foods, or the dish's.
    var trayRowCount: Int { mode.isDish ? items.count : slotFoods.count }

    // MARK: - Bars

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            if mode.isDish {
                Button(Strings.active.searchCancel, action: cancelDish).pnBarControl()
            } else {
                // Every add is already saved: nothing to cancel.
                Button(Strings.active.addScreenClose) { dismiss() }
                    .pnBarControl()
                    .accessibilityIdentifier("add-close")
            }
        }
        ToolbarItem(placement: .principal) {
            if mode.isDish {
                Text(dishTitle).font(.headline).foregroundStyle(header.foreground).lineLimit(1)
            } else {
                slotControl
            }
        }
        // Dish mode has nothing to put there: no quick add, and the screen already saves a dish.
        if !mode.isDish {
            ToolbarItem(placement: .primaryAction) { screenMenu.tint(header.tint) }
        }
    }

    /// The snackbars (a delete, a failure, a dictation), above the collapsed tray; an add has none here, its
    /// "Annuler" is in the tray's strip. While the search field has the keyboard the tray steps
    /// aside, so a small phone shows more results; a snackbar stays, just above the keyboard.
    @ViewBuilder
    private var bottomBar: some View {
        VStack(spacing: 0) {
            dictationSnackbar
                .transition(.move(edge: .bottom).combined(with: .opacity))
            if let offer = editor.offer, !mode.isDish {
                UndoSnackbar(offer: offer) { editor.undo() }
                    .id(offer.id)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
            if MealTray.isShown(rowCount: trayRowCount) && !tray.isExpanded && !isQueryFocused
                && !isReviewWeightFocused {
                Group { if mode.isDish { collapsedTray } else { collapsedSlotTray } }
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeOut(duration: 0.25), value: isQueryFocused)
        .animation(.easeOut(duration: 0.2), value: editor.offer?.id)
        .animation(.easeOut(duration: 0.2), value: dictation.sendFlow.snackbar?.id)
    }

    // MARK: - Slot

    /// The title, "Déjeuner ⌄" (meal-logging topic 3, decision 13): which slot of the day the screen shows and
    /// adds to. Choosing another moves nothing. The time is never shown.
    var slotControl: some View {
        Menu {
            ForEach(MealSlot.allCases.sorted { $0.order < $1.order }, id: \.self) { candidate in
                Button {
                    slot = candidate
                } label: {
                    if candidate == slot {
                        Label(Strings.active.mealSlotName(candidate), systemImage: "checkmark")
                    } else {
                        Text(Strings.active.mealSlotName(candidate))
                    }
                }
            }
        } label: {
            HStack(spacing: 4) {
                Text(Strings.active.mealSlotName(slot)).font(.headline).foregroundStyle(header.foreground)
                Image(systemName: "chevron.down").font(.caption.weight(.semibold)).foregroundStyle(header.tint)
            }
        }
        .accessibilityLabel(Strings.active.journalDaySlotPickerA11y(Strings.active.mealSlotName(slot)))
        .accessibilityHint(Strings.active.journalDaySlotPickerHint)
        .accessibilityIdentifier("meal-slot-control")
    }

    /// The slot's foods now, as Aujourd'hui and the Journal list them.
    var slotFoods: [MealItem] {
        DayMeals(day: day, journal: store, recognition: recognitionStore).foods(in: slot)
    }

    /// The meal and day the screen is on, which the captures made here keep.
    var captureMeal: CaptureMeal { CaptureMeal(slot: slot, day: localDay(day)) }

    /// When a food put into the slot is dated: the time of the capture it comes from when that is in this meal,
    /// else `slotTime` (the editor's default).
    private func captureDate(_ capture: RecognitionEntry?) -> Date? {
        guard let capture = capture ?? sourceCapture, capture.filedMeal() == captureMeal else { return nil }
        return capture.mealDate()
    }

    /// Foods go in: into the slot at once (one action, one "Annuler"), or into the dish being composed. The
    /// keyboard goes down: the person sees the slot bar with the add's strip, and
    /// the query stays for the next food; typing in the field again brings the keyboard back.
    ///
    /// `food` is the food of "À vérifier" they come from; while another is searched for one (`replacing`), any add
    /// answers for it.
    func put(_ rows: [MealIngredient], for food: CaptureReview.Food? = nil) {
        guard !rows.isEmpty else { return }
        let reviewed = food ?? replacing
        isQueryFocused = false
        if mode.isDish {
            items.append(contentsOf: rows)
        } else if let patch = editor.add(
            rows.map { $0.asMealItem() }, to: slot, on: day,
            at: captureDate(reviewed.flatMap { recognitionStore.entry($0.captureId) }), offersUndo: false) {
            strip.added(patch.upserts.flatMap(\.items).map(\.id))
            lastAddPatch = patch
            ticksBeforeLastAdd = (addedRecipeIds, appliedDishIds)
            if let reviewed { finishReview(of: reviewed) }
        }
    }

    /// The strip's "Annuler": the last add's foods go, and the strip with them.
    func undoLastAdd() {
        guard let lastAddPatch else { return }
        isStripWeightFocused = false
        editor.undoAdd(lastAddPatch)
        self.lastAddPatch = nil
        (addedRecipeIds, appliedDishIds) = ticksBeforeLastAdd
        strip.dismiss()
    }

    /// The strip's "OK": the strip closes and the bar's summary with "Terminé" comes back. Its changes
    /// are saved already.
    func closeStrip() {
        isStripWeightFocused = false
        lastAddPatch = nil
        strip.dismiss()
    }

    /// A tap on a ticked row: the slot's latest food with that ingredient goes into the strip, as after its "+",
    /// for its quantity (proposal E; its cooking and the rest are on the meal's page); in dish mode, the tray opens
    /// on its row.
    func openAdded(ingredientId: String) {
        isQueryFocused = false
        if mode.isDish {
            guard let index = foodToOpen(ingredientId: ingredientId, slotIngredientIds: items.map(\.ingredientId))
            else { return }
            tray = MealTray(isExpanded: true, openRow: items[index].id)
        } else {
            let foods = slotFoods
            guard let index = foodToOpen(ingredientId: ingredientId, slotIngredientIds: foods.map(\.ingredientId))
            else { return }
            lastAddPatch = nil
            strip.added([foods[index].recordId])
        }
    }

    // MARK: - Menu

    /// "•••": Saisie rapide (typing "350" in the field also works) and Enregistrer comme plat (the slot's
    /// foods).
    var screenMenu: some View {
        Menu {
            Button {
                isQuickAdding = true
            } label: {
                Label(Strings.active.addScreenMenuQuickAdd, systemImage: "bolt")
            }
            Button {
                isSavingSlotDish = true
            } label: {
                Label(Strings.active.slotMenuSaveAsDish, systemImage: "square.and.arrow.down")
            }
            .disabled(!slotFoods.contains { !$0.isQuickAdd })
        } label: {
            Image(systemName: "ellipsis")
                .font(.body.weight(.semibold))
                .foregroundStyle(header.barIcon)
                .frame(width: 32, height: 32)
                .pnBarMenuLabel()
        }
        .accessibilityLabel(Strings.active.mealBuilderMenuA11y)
    }

    // MARK: - Dish mode

    /// The title in dish mode: the dish's name, or "Nouveau plat".
    var dishTitle: String {
        if case .dish(let id?) = mode, let dish = shortcuts.dish(id) { return dish.name }
        return Strings.active.dishesNew
    }

    /// The dish's foods as a dish keeps them: quick adds have no food and are left out.
    var dishItems: [DishItem] { items.filter { !$0.isQuickAddRow }.map(DishItem.init(row:)) }

    /// The whole energy of those foods from the API's last answer, when it is in and covers them all, so a
    /// dish saved from here shows its kcal per portion at once.
    var answeredKcalTotal: NutrientSum? {
        guard let results, results.count == items.count, !hasNoCountableResult else { return nil }
        let foods = zip(items, results).filter { !$0.0.isQuickAddRow }.map(\.1)
        return DishNutrition.kcalTotal(foods)
    }

    /// Foods that leaving would drop: a new dish holding some, or a dish whose foods changed.
    var hasUnsavedDish: Bool {
        mode.isDish && !hasSaved && dishItems != openedDishItems
    }

    /// "Annuler" in dish mode: asks first when foods would be lost.
    private func cancelDish() {
        if hasUnsavedDish { isConfirmingDiscard = true } else { dismiss() }
    }

    /// The tray's button in dish mode: a new dish asks for its name and servings, an existing one takes
    /// the foods as they are now.
    func saveDish() {
        guard !hasSaved, results != nil else { return }
        if mode.asksForName {
            isSavingDish = true
            return
        }
        guard case .dish(let id?) = mode else { return }
        hasSaved = true
        shortcuts.updateItems(of: id, to: dishItems, kcalTotal: answeredKcalTotal)
        onDishSaved?(id)
        dismiss()
    }
}

/// "Saisie rapide": an energy figure with no food behind it, for the times a food cannot be found. The same
/// bounds as typing "350" in the search field (`parseQuickAddKcal`, 1 to 5000).
struct QuickAddSheet: View {
    @Environment(\.pnTheme) private var theme
    let onAdd: (Int) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        let t = Strings.active
        NavigationStack {
            Form {
                TextField(t.addScreenQuickAddField, text: $text)
                    .keyboardType(.numberPad)
                    .focused($isFocused)
                    .accessibilityLabel(t.addScreenQuickAddField)
                Text(t.quickAddNote).font(.footnote).foregroundStyle(theme.foregroundSoft)
            }
            .navigationTitle(t.addScreenMenuQuickAdd)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(t.searchCancel) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(t.feedbackAdd) {
                        if let kcal = parseQuickAddKcal(text) {
                            onAdd(kcal)
                            dismiss()
                        }
                    }
                    .disabled(parseQuickAddKcal(text) == nil)
                }
            }
            .onAppear { isFocused = true }
        }
        .presentationDetents([.medium])
    }
}
