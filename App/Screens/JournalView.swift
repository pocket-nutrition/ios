// SPDX-License-Identifier: MPL-2.0

import SwiftUI
import PocketNutritionCore
import PocketNutritionVault

/// The meals kept on this device, with the dictations and meal photos that are not meals yet shown in their
/// day as outlined "meal in progress" rows (see `JournalCaptureRow`).
///
/// Two tabs show it (`RootTabView`): Aujourd'hui, today's slots then "Bilan du jour" (`TodayView`, step 3 of
/// website#191), and Journal, one day at a time (`JournalDayView`, step 4). Both share this view's sheets,
/// captures and builder.
///
/// This screen has no counterpart in the sandbox — the prototype persists nothing. It exists because
/// a food diary that forgets is not a diary, and it is the reason the app needs its own privacy copy
/// rather than the sandbox's "aucune donnée personnelle n'est conservée".
struct JournalView: View {

    /// Which days the tab shows.
    enum Scope {
        /// Aujourd'hui: today only.
        case today
        /// Journal: one day at a time, picked from a week strip.
        case all

        var tab: AppTab { self == .today ? .today : .journal }
    }

    let scope: Scope

    @Environment(JournalStore.self) private var store
    @State private var composerTarget: ComposerTarget?
    @Environment(RecognitionEntryStore.self) private var recognitionStore
    @Environment(RecognitionCoordinator.self) private var recognition
    /// A ready capture whose result needs a look before it can become a meal (nothing usable, or a lookup
    /// that failed and may be retried).
    @State private var reviewCapture: RecognitionEntry?
    /// Set while a ready capture's ingredients are being looked up, so a second tap does nothing.
    @State private var openingCaptureId: String?
    @Environment(MealShortcutsStore.self) private var shortcuts
    /// A slot's foods being saved as a dish, from the Journal's slot menu.
    @State private var dishItems: DishItems?
    @State private var isShowingVault = false
    /// Cached: the Keychain is read when the screen appears and when the vault sheet closes, never in `body`.
    @State private var isVaultLinked = VaultInbox.live() != nil
    @AppStorage("vaultCardDismissed") private var isVaultCardDismissed = false
    @Environment(TargetsStore.self) private var targets
    @Environment(ReferenceIntakesStore.self) private var reference
    @AppStorage(TargetsFeature.defaultsKey) private var isTargetsEnabled = TargetsFeature.defaultEnabled
    @State private var detailDay: TargetsDay?
    @State private var isShowingQuestionnaire = false
    /// The Journal's day. Today when the tab first shows.
    @State private var selectedDay = Date()
    @State private var isPickingDate = false
    /// Adds, edits, moves, deletes and copies of single foods, with their undo snackbar (website#201).
    @Environment(SlotFoodEditor.self) private var editor
    /// The food whose sheet is open.
    @State private var openFood: FoodRef?

    var body: some View {
        NavigationStack {
            Group {
                if scope == .today {
                    today
                } else if store.meals.isEmpty && recognitionStore.entries.isEmpty {
                    emptyState
                } else {
                    journalDay
                }
            }
            .background(PnColor.surfacePaper)
            // Both tabs' titles are the bar's serif large title (decision 9; see PocketNutritionApp).
            .navigationTitle(scope == .today ? Strings.active.todayTitle : Strings.active.tabJournal)
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                // About and Settings left this bar for the Réglages tab.
                if scope == .all {
                    ToolbarItem(placement: .primaryAction) {
                        Button {
                            isPickingDate = true
                        } label: {
                            Label(Strings.active.journalDayCalendarA11y, systemImage: "calendar")
                        }
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button(action: addMeal) {
                        Label(Strings.active.journalAdd, systemImage: "plus")
                    }
                }
            }
            .sheet(isPresented: $isPickingDate) { datePicker }
            .fullScreenCover(item: $composerTarget) { target in
                switch target {
                case .capture(let entry, let rows):
                    MealBuilderView(capture: entry, rows: rows)
                case .slot(let slot, let day):
                    MealBuilderView(slot: slot, day: day ?? Date())
                }
            }
            .sheet(item: $dishItems) { source in
                SaveDishSheet(items: source.items) { name, servings in
                    shortcuts.saveDish(
                        name: name, servings: servings, items: source.items.compactMap(DishItem.init(item:)),
                        kcalTotal: source.items.loggedKcalTotal)
                }
            }
            .sheet(item: $reviewCapture) { entry in
                NavigationStack {
                    VoiceReviewView(localId: entry.localId) { rows in
                        reviewCapture = nil
                        // After the sheet is gone: SwiftUI will not present over a sheet that is leaving.
                        Task { @MainActor in
                            try? await Task.sleep(for: .milliseconds(450))
                            composerTarget = .capture(entry, rows)
                        }
                    }
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button(Strings.active.aboutClose) { reviewCapture = nil }
                        }
                    }
                }
            }
            // Captures in the journal move on by themselves: sending, then following each ticket.
            .onAppear {
                recognition.start()
                recognition.refreshProcessingOnce()
                // The vault may have been linked from the Réglages tab since this tab last showed.
                isVaultLinked = VaultInbox.live() != nil
            }
            .sheet(isPresented: $isShowingVault, onDismiss: { isVaultLinked = VaultInbox.live() != nil }) {
                VaultView()
            }
            .sheet(item: $detailDay) { day in
                DayDetailView(day: day.id, reader: targetsReader)
            }
            .sheet(isPresented: $isShowingQuestionnaire) { QuestionnaireView() }
            .sheet(item: $openFood) { ref in SlotFoodSheet(itemId: ref.id) }
            .overlay(alignment: .bottom) {
                if let offer = editor.offer, composerTarget == nil {
                    UndoSnackbar(offer: offer) { editor.undo() }
                        .id(offer.id)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(.easeOut(duration: 0.2), value: editor.offer?.id)
        }
    }

    private func deleteFood(_ item: MealItem) {
        Task { await editor.delete(item.id) }
    }

    /// Centred when it fits, scrolled on a small screen or with large text.
    private var emptyState: some View {
        ViewThatFits(in: .vertical) {
            emptyStateContent
                .frame(maxHeight: .infinity)
            ScrollView { emptyStateContent }
        }
    }

    private var emptyStateContent: some View {
        VStack(spacing: 16) {
            Text("🥗").font(.system(size: 44))
            Text(Strings.active.journalEmpty)
                .font(.subheadline)
                .foregroundStyle(PnColor.inkSoft)
                .multilineTextAlignment(.center)
            waysToLog
            Button(Strings.active.journalAdd, action: addMeal)
                .buttonStyle(PrimaryButtonStyle())
                .padding(.top, 4)
            if isTargetsEnabled && !targets.isConfigured {
                Button(Strings.active.targetsSetMine) { isShowingQuestionnaire = true }
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(PnColor.brandLeafDeep)
                    .accessibilityIdentifier("set-my-targets")
            }
            // Shown on the empty state rather than buried in a settings screen: the one moment the
            // user is deciding whether to trust the app with a diary is before they start one.
            Text(Strings.active.journalPrivacy)
                .font(.caption)
                .foregroundStyle(PnColor.inkSoft)
                .multilineTextAlignment(.center)
                .padding(.top, 8)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 32)
        .frame(maxWidth: .infinity)
    }

    /// The four ways to log a meal, for a first launch: the builder holds all four, but its icons say
    /// nothing until tapped.
    private var waysToLog: some View {
        let t = Strings.active
        let ways: [(icon: String, title: String, detail: String)] = [
            ("magnifyingglass", t.journalWaySearch, t.journalWaySearchDetail),
            ("mic", t.journalWayVoice, t.journalWayVoiceDetail),
            ("camera", t.journalWayPhoto, t.journalWayPhotoDetail),
            ("barcode.viewfinder", t.journalWayBarcode, t.journalWayBarcodeDetail),
        ]
        return VStack(alignment: .leading, spacing: 12) {
            Text(t.journalWaysTitle)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(PnColor.brandLeafDeep)
            ForEach(ways, id: \.icon) { way in
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Image(systemName: way.icon)
                        .foregroundStyle(PnColor.brandLeafDeep)
                        .frame(width: 22)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(way.title)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(PnColor.inkDefault)
                        Text(way.detail)
                            .font(.footnote)
                            .foregroundStyle(PnColor.inkSoft)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .pnCard()
    }

    /// Offered once the person has a first meal, which is when a vault starts to mean something. It can be
    /// dismissed for good; the vault stays reachable from Settings and from the microphone.
    private var vaultCard: some View {
        let t = Strings.active
        return VStack(alignment: .leading, spacing: 8) {
            Label(t.journalVaultCardTitle, systemImage: "lock.shield")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(PnColor.brandLeafDeep)
            Text(t.journalVaultCardBody)
                .font(.footnote)
                .foregroundStyle(PnColor.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Button(t.journalVaultCardAction) { isShowingVault = true }
                    .buttonStyle(PrimaryButtonStyle())
                Button(t.journalVaultCardLater) { isVaultCardDismissed = true }
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(PnColor.inkSoft)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .pnCard()
    }

    /// Aujourd'hui: the key figure, the four slots, then "Bilan du jour". While the journal is empty, the
    /// privacy line takes the card's place; the slots' "+" and the bar's "+" open the add screen, whose tiles
    /// show the ways to log.
    private var today: some View {
        TodayView(
            add: { composerTarget = .slot($0, day: nil) },
            openFood: { openFood = FoodRef(id: $0.id) },
            deleteFood: deleteFood,
            saveDish: { dishItems = DishItems(items: $0) },
            copyYesterday: { meals, slot in editor.copyYesterday(meals, to: slot) },
            openingCaptureId: openingCaptureId,
            openCapture: open,
            openDayDetail: { detailDay = TargetsDay(id: $0) },
            header: {
                if recognitionStore.isBlocked || !recognitionStore.unsavedClips.isEmpty {
                    storageBanner
                        .padding(14)
                        .background(PnColor.surfaceCream, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .padding(.top, 10)
                }
            },
            firstLaunch: {
                // The four ways to log live in the add screen's tiles now (step 5); the privacy line stays.
                Text(Strings.active.journalPrivacy)
                    .font(.caption)
                    .foregroundStyle(PnColor.inkSoft)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 8)
            })
    }

    /// The "+": today's meal builder, on the slot of the current time (changeable in the builder).
    private func addMeal() {
        let now = Date()
        composerTarget = .slot(scope.tab.addMealSlot(at: now) ?? mealSlot(for: now), day: nil)
    }

    /// The Journal tab: the selected day, slot by slot. The vault card sits above the slots, where the
    /// journal always offered it.
    private var journalDay: some View {
        JournalDayView(
            selectedDay: $selectedDay,
            openingCaptureId: openingCaptureId,
            add: { slot, day in composerTarget = .slot(slot, day: day) },
            openFood: { openFood = FoodRef(id: $0.id) },
            deleteFood: deleteFood,
            openCapture: open,
            saveDish: { dishItems = DishItems(items: $0) },
            openDayDetail: { detailDay = TargetsDay(id: $0) },
            header: {
                if recognitionStore.isBlocked || !recognitionStore.unsavedClips.isEmpty {
                    storageBanner
                        .padding(14)
                        .background(PnColor.surfaceCream, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .padding(.bottom, 10)
                }
                if !isVaultLinked && !isVaultCardDismissed {
                    vaultCard.padding(.bottom, 6)
                }
            },
            footer: { EmptyView() })
    }

    /// "Choisir une date": any day up to today, weeks from Monday like the strip; picking one closes the sheet
    /// on it.
    private var datePicker: some View {
        NavigationStack {
            DatePicker(
                Strings.active.journalDayCalendarA11y,
                selection: Binding(get: { selectedDay }, set: { selectedDay = $0; isPickingDate = false }),
                in: ...Date(), displayedComponents: [.date]
            )
            .datePickerStyle(.graphical)
            .mondayFirstWeek(locale: Locale(identifier: LanguageSettings.shared.effective == "en" ? "en_US" : "fr_FR"))
            .padding()
            .navigationTitle(Strings.active.journalDayCalendarA11y)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(Strings.active.slotMenuCancel) { isPickingDate = false }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private var targetsReader: TargetsReader {
        TargetsReader(journal: store, targets: targets, reference: reference)
    }

    /// What a tap on a capture does, by state. A ready one goes straight to the meal builder with its best
    /// matches, editable; only a result that needs a look (nothing usable, a lookup to retry) opens the review.
    private func open(_ entry: RecognitionEntry) {
        switch entry.state {
        case .pendingUpload, .needsRetry:
            recognition.sendNow(entry.localId)
        case .ready:
            guard let result = entry.result else { return }
            openingCaptureId = entry.localId
            Task {
                let selections = result.items.map { ImportSelection(item: $0, candidate: $0.candidates.first) }
                let outcome = await RecognitionImporter.resolve(selections, lang: LanguageSettings.shared.effective)
                openingCaptureId = nil
                if !outcome.rows.isEmpty, canDiscardAfterImport(skips: outcome.skipped.map(\.kind)) {
                    composerTarget = .capture(entry, outcome.rows)
                } else {
                    reviewCapture = entry
                }
            }
        case .processing, .unrecoverable:
            break
        }
    }

    /// Recordings or photos that could not be stored: never hidden behind an empty-looking journal.
    private var storageBanner: some View {
        HStack(spacing: 12) {
            Text(Strings.active.voiceStorageUnavailable).font(.footnote).foregroundStyle(PnColor.inkDefault)
            Spacer(minLength: 0)
            Button(Strings.active.retry) {
                recognitionStore.retryUnsavedClips().forEach { recognition.track($0.localId) }
                recognition.start()
            }
            .font(.footnote.weight(.semibold))
        }
    }
}

/// What the add screen's `fullScreenCover` is showing: a slot of a day, or a capture whose foods go into its
/// slot. A saved food is edited in its own sheet (`SlotFoodSheet`), never by reopening its whole meal.
///
/// A single presented item rather than two booleans, so the cover can never end up representing both at
/// once — a state a pair of `Bool`s would have allowed by construction.
private enum ComposerTarget: Identifiable {
    /// A dictation or photo made into foods: the add screen opens on the capture's slot and day, adds its rows
    /// at once (dated at the capture), then deletes the capture.
    case capture(RecognitionEntry, [MealIngredient])
    /// A slot's "+" on Aujourd'hui, a slot's "+" in the Journal (on its selected day), or the navigation
    /// bar's "+" on the slot of the current time: the add screen on that slot of that day. `day` nil is today.
    case slot(MealSlot, day: Date?)

    /// Fixed rather than freshly generated, since a slot carries no identity of its own: a random UUID
    /// re-computed on every access would look like a *different* item to SwiftUI on each diff, which is
    /// exactly the identity churn `Identifiable` exists to avoid. `newId` is the fallback for a capture
    /// whose id is not a UUID.
    private static let newId = UUID()
    private static let slotIds = Dictionary(uniqueKeysWithValues: MealSlot.allCases.map { ($0, UUID()) })

    var id: UUID {
        switch self {
        case .capture(let entry, _): UUID(uuidString: entry.localId) ?? Self.newId
        case .slot(let slot, _): Self.slotIds[slot] ?? Self.newId
        }
    }
}

/// A food of a slot as a sheet item: its sheet follows the food by its id.
private struct FoodRef: Identifiable {
    let id: UUID
}

/// A slot's foods as a sheet item, for "Enregistrer comme plat".
private struct DishItems: Identifiable {
    let id = UUID()
    let items: [MealItem]
}

/// A journal day as a sheet item ("YYYY-MM-DD").
private struct TargetsDay: Identifiable {
    let id: String
}

/// The one filled button style in the app, from the design tokens rather than SwiftUI defaults.
extension View {
    /// The design system's card: white fill, rounded corner, **and a hairline border**.
    ///
    /// The border is not decoration. `surfaceCard` is #FFFFFF and `surfacePaper` is #FAF7F0, which is a
    /// contrast ratio of **1.07:1** — indistinguishable. Every card in the app was therefore a white
    /// shape on a white background with nothing marking where it began or ended, which is what makes a
    /// screen read as "white on white" even when all its text passes contrast comfortably.
    ///
    /// `pocket-nutrition-design` had this right all along and the app simply dropped it:
    /// `.card { background:#fff; border:1px solid var(--line); … }`. `inkLine` is that `--line`, the
    /// same token the row dividers already use. A boundary only has to be perceivable, not legible, so
    /// the 1.40:1 it lands at against the card is doing its job.
    func pnCard(cornerRadius: CGFloat = 14) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return self
            .background(PnColor.surfaceCard)
            .clipShape(shape)
            .overlay(shape.stroke(PnColor.inkLine, lineWidth: 1))
    }

    /// The design system's text input, including its focus state.
    ///
    /// Distinct from `pnCard()` on purpose, even though the unfocused appearance is nearly the same
    /// white-plus-hairline. A card is a passive container; a field is a control, so it needs a focus
    /// affordance and the deck gives it a specific one — **brand green**, where every other focusable
    /// element uses the carrot accent ring. `semantic-map.json` flags that asymmetry and asks a port to
    /// preserve it rather than unify the two, so this is the modifier that honours it.
    ///
    /// Radius is `PnRadius.small` (10 pt), not the card's 18: the deck gives inputs their own radius,
    /// and reusing the card's made the Android and iOS fields visibly different shapes.
    func pnInput(focused: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: PnRadius.small, style: .continuous)
        return self
            .background(PnRole.inputDefaultBackground)
            .clipShape(shape)
            .overlay(
                shape.stroke(
                    focused ? PnRole.inputFocusBorderColor : PnRole.inputDefaultBorderColor,
                    lineWidth: focused ? 1.5 : 1
                )
            )
            // The 3 pt ring is drawn outside the border, as a stroked shape rather than a shadow, so it
            // cannot bleed into the field's own fill and change the text's background.
            .overlay(
                shape
                    .stroke(PnRole.inputFocusRingColor, lineWidth: 3)
                    .padding(-2)
                    .opacity(focused ? 1 : 0)
            )
            .animation(.easeOut(duration: 0.15), value: focused)
    }
}

/// The filled primary action, including its disabled appearance.
///
/// The disabled look lives here rather than at each call site, and that is the fix for a real
/// legibility bug: the meal builder used to wrap this button in `.opacity(0.4)`. Opacity fades the
/// fill and the label *together*, so a white label over a deep-green fill became a near-white label
/// over a washed-out grey-green one — measured at **2.23:1**, below even WCAG's 3.0 floor for large
/// text. It was the worst contrast anywhere in the app, and it sat on the screen's main call to action.
///
/// Disabled is now a muted fill with dark text — cream + inkSoft, **6.12:1** — rather than a faded
/// copy of the enabled state. It still reads as inert, because the fill drops from deep green to a
/// pale cream while the label stops being white, but it stays readable, which matters here: the label
/// is `Analyser le repas (0 aliment)`, and the count is the very thing telling you why you cannot
/// press it.
///
/// The design deck defines no disabled state for `.btn-primary`, so this pairing is a local decision.
/// It should go back into pocket-nutrition-design before a third client needs it.
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        return configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(isEnabled ? PnRole.buttonPrimaryForeground : PnColor.inkSoft)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(isEnabled ? PnRole.buttonPrimaryBackground : PnColor.surfaceCream)
            .clipShape(shape)
            // A border on the disabled state only. Enabled, the deep-green fill is 6.85:1 against paper
            // and the shape is unmistakable. Disabled, the cream fill measures **1.12:1** against the
            // paper behind it — so while the *label* is a comfortable 6.12:1, the button had no
            // perceivable edge and read as a stray line of text rather than a control you cannot press
            // yet. WCAG 1.4.11 asks for 3:1 on a control's boundary; a hairline of ink.line does not get
            // there either, but it is the deck's own line token and it does make the shape visible.
            .overlay(shape.stroke(PnColor.inkLine, lineWidth: isEnabled ? 0 : 1))
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}

/// The secondary action, the deck's `.btn-ghost`: a leaf-deep label in a 1.5 pt leaf-deep outline on no fill,
/// the same shape and height as `PrimaryButtonStyle` so the two stack as one family.
struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        return configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(PnColor.brandLeafDeep)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .contentShape(shape)
            .overlay(shape.strokeBorder(PnColor.brandLeafDeep, lineWidth: 1.5))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}
