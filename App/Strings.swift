// SPDX-License-Identifier: MPL-2.0

import PocketNutritionCore

/// Copy for the app, in whichever language is currently active.
///
/// WHERE THESE COME FROM
/// Every requirement here is transcribed **verbatim** from `contract/data/strings/fr.json`'s `fr`
/// and `en` values — the copy deck all three clients share — and carries the contract key it came
/// from. A few entries are marked "client-authored": no sandbox equivalent exists to transcribe
/// from, so both languages were written directly in this file, candidates for upstreaming into the
/// deck's `app` scope in a future `CONTRACTS_VERSION` bump — the same path the whole `about.*` group
/// and the barcode-scan strings once took.
///
/// One deliberate difference from the deck: French elisions use the typographic apostrophe ’ even
/// where the deck still has a straight one. `FrenchApostropheTests` fails on a straight one.
///
/// TWO IMPLEMENTATIONS, ONE PROTOCOL, NOT TWO LOOSE ENUMS
/// Before contract 2.0.0 this was a single `enum Fr` of `static let`s — correct while there was only
/// one language. Splitting into `FrStrings`/`EnStrings` behind this protocol keeps every property a
/// compile-time-checked member (a typo is still a build error, the property this design always had
/// over a runtime dictionary lookup) while adding something the old enum could not: the compiler now
/// *enforces* that `EnStrings` has every member `FrStrings` has. Call sites read `Strings.active.x`,
/// which re-resolves to the active language on every read — see `Strings.active` below.
protocol AppStrings: TargetsStrings {

    // MARK: - App

    /// contract: app.brand — "Product name. Never translated."
    var brand: String { get }

    // MARK: - Journal
    //
    // contract: journal.*, scope `app`. The sandbox persists nothing and so has no journal; this group
    // was written for the native clients and lives in the deck under the scope that says so.

    /// contract: journal.title
    var journalTitle: String { get }
    /// contract: journal.empty
    var journalEmpty: String { get }
    /// contract: journal.add
    var journalAdd: String { get }
    /// contract: journal.delete
    var journalDelete: String { get }
    /// contract: journal.privacy — marked REQUIRED there rather than optional. The deck's own
    /// `welcome.privacy` claims no personal data is kept at all, which is false for an app that
    /// persists a diary — this is the corrected line for the apps.
    var journalPrivacy: String { get }
    /// The empty journal's four ways to log a meal, in the order the issue lists them. Voice
    /// and photo say they go through the vault, as a fact rather than a prompt to set one up.
    var journalWaysTitle: String { get }
    var journalWaySearch: String { get }
    var journalWaySearchDetail: String { get }
    var journalWayVoice: String { get }
    var journalWayVoiceDetail: String { get }
    var journalWayPhoto: String { get }
    var journalWayPhotoDetail: String { get }
    var journalWayBarcode: String { get }
    var journalWayBarcodeDetail: String { get }

    // MARK: - Tabs
    //
    // contract: tabs.* (2.10.0). The tab bar's four labels, which VoiceOver also reads. Android shows
    // "Paramètres" for the last one (`platforms.android`); this app keeps "Réglages".

    var tabToday: String { get }
    var tabJournal: String { get }
    var tabDishes: String { get }
    var tabSettings: String { get }
    /// contract: today.title — the Aujourd'hui tab's navigation title.
    var todayTitle: String { get }
    /// contract: dishes.emptyTitle — Mes plats with no dish saved yet.
    var dishesEmptyTitle: String { get }

    // MARK: - Mes plats
    //
    // contract: dishes.* (2.10.0), addScreen.saveDish. The Mes plats tab of the meal-logging rework (topic 4,
    // step 6): the list, the detail editor and dish mode in the add screen.

    var dishesTitle: String { get }
    var dishesFilterPlaceholder: String { get }
    /// contract: dishes.ingredients — "5 ingrédients", the second line of a dish row.
    func dishesIngredients(_ count: Int) -> String
    /// contract: dishes.perPortion — "la portion", under a row's kcal.
    var dishesPerPortion: String { get }
    /// contract: dishes.kcalPerPortion — "kcal la portion", after the detail's figure.
    var dishesKcalPerPortion: String { get }
    var dishesNew: String { get }
    var dishesEmptyAction: String { get }
    var dishesRenameA11y: String { get }
    var dishesServingsLabel: String { get }
    /// contract: dishes.servings — the servings stepper's value, "1 portion".
    func dishesServings(_ count: Int) -> String
    var dishesIngredientsHeader: String { get }
    var dishesAddIngredient: String { get }
    var dishesChooseOtherMeal: String { get }
    var dishesDuplicate: String { get }
    func dishesDuplicateName(_ name: String) -> String
    var dishesDelete: String { get }
    func dishesDeleteConfirm(_ name: String) -> String
    var dishesDeleteBody: String { get }
    /// contract: addScreen.saveDish — the tray's button in dish mode.
    var addSaveDish: String { get }
    /// contract: dishes.toCheck — badge on a dish food imported by its name only.
    var dishesToCheck: String { get }

    // MARK: - Shared dish file
    //
    // contract: dishFile.* (2.10.0). Mes plats' ••• menu, the `.pndishes` file it writes, and the import
    // sheet (meal-logging topic 6, step 7).

    /// The list's "•••" button. Client-authored: the deck names the menu's entries, not the button.
    var dishesMenuA11y: String { get }
    /// Client-authored: the dish screen's "•••", "Options du plat" (it read "Options du repas").
    var dishMenuA11y: String { get }
    var dishFileExport: String { get }
    /// Also the import sheet's title.
    var dishFileImport: String { get }
    /// contract: dishFile.fileName — "Mes plats {date}.pndishes", `{date}` left for `dishFileName`.
    var dishFileNameTemplate: String { get }
    func dishFileSummaryDishes(_ count: Int) -> String
    func dishFileSummaryFavourites(_ count: Int) -> String
    var dishFileAlreadyHere: String { get }
    var dishFileRecalculated: String { get }
    func dishFileImportAction(_ count: Int) -> String
    var dishFileCancel: String { get }
    func dishFileImported(_ count: Int) -> String
    var dishFileErrorNewer: String { get }
    var dishFileErrorInvalid: String { get }
    var dishFileErrorEmpty: String { get }
    var dishFileLabelFallback: String { get }

    // MARK: - Journal, one day at a time
    //
    // contract: journalDay.*, mealSlots.*, slotMenu.* (2.10.0), today.notLoggedYet. The Journal tab of the
    // meal-logging rework (topic 2): a week strip, slot sections with one "+" and the slot menu, one row
    // per food. Each slot phrase is written out per slot, since the French article changes with the slot.

    /// contract: mealSlots.addTo — the slot header's "+".
    func mealSlotAddTo(_ slot: MealSlot) -> String
    /// contract: mealSlots.options — the slot menu button (•••).
    func mealSlotOptions(_ slot: MealSlot) -> String
    /// contract: mealSlots.delete — the slot menu's destructive item.
    func mealSlotDelete(_ slot: MealSlot) -> String
    /// contract: mealSlots.deleteConfirm — the title of its confirmation.
    func mealSlotDeleteConfirm(_ slot: MealSlot) -> String
    /// contract: slotMenu.deleteBody / deleteAction / cancel.
    var slotMenuDeleteBody: String { get }
    var slotMenuDeleteAction: String { get }
    var slotMenuCancel: String { get }
    /// contract: journalDay.calendarA11y — the calendar button beside the week strip.
    var journalDayCalendarA11y: String { get }
    /// contract: journalDay.loggedDayA11y — a week-strip day with a dot; `date` in the long date format.
    func journalDayLoggedA11y(_ date: String) -> String
    /// contract: journalDay.macroSummary — whole grams, already formatted.
    func journalDayMacroSummary(protein: String, carbs: String, fat: String) -> String
    /// contract: journalDay.slotPickerA11y / slotPickerHint — the add screen's "Déjeuner ⌄" title.
    func journalSlotPickerA11y(_ slot: MealSlot) -> String
    var journalSlotPickerHint: String { get }
    /// contract: today.notLoggedYet — an empty slot: never "0 kcal".
    var todayNotLoggedYet: String { get }

    // MARK: - One slot view
    //
    // contract: slotFoods.* (2.12.0, 2.13.0). A slot on Aujourd'hui and in the Journal is one list
    // of foods: a food's sheet, its swipe to delete with an undo snackbar, and an empty slot's copy of yesterday's
    // same slot. Part C: every add is saved at once, and a food waits for its figures ("calcul…", "à calculer").

    /// contract: slotFoods.editA11y — VoiceOver action on a food row; the other is `journalDelete`.
    var slotFoodEditA11y: String { get }
    /// contract: slotFoods.deleteFood — the food sheet's destructive button.
    var slotFoodDelete: String { get }
    /// contract: slotFoods.deleted — the undo snackbar after a food is deleted.
    func slotFoodDeleted(_ food: String) -> String
    /// contract: slotFoods.undo — the snackbars' action.
    var slotFoodUndo: String { get }
    /// contract: slotFoods.computing / saved — after the sheet's P/G/L line.
    var slotFoodComputing: String { get }
    var slotFoodSaved: String { get }
    /// contract: slotFoods.sameAsYesterday — an empty Petit-déjeuner or En-cas on Aujourd'hui.
    var slotFoodSameAsYesterday: String { get }
    /// contract: slotFoods.sameAsYesterdayLunch / sameAsLastNight — the two lines of an empty Déjeuner or Dîner.
    var slotFoodSameAsYesterdayLunch: String { get }
    var slotFoodSameAsLastNight: String { get }
    /// contract: slotFoods.added.one / many — the undo snackbar after that copy, or after several foods added.
    func slotFoodsAdded(_ count: Int) -> String
    /// contract: slotFoods.addedFood — the undo snackbar after one food is added in the add screen.
    func slotFoodAdded(_ food: String) -> String
    /// contract: slotFoods.toCompute — a food saved without its figures, asked again every 30 s.
    var slotFoodToCompute: String { get }
    /// contract: slotFoods.retryOffline / retryUnreachable — the retry line's countdown, "Hors ligne · nouvel
    /// essai dans 24 s".
    func slotFoodRetry(_ reason: PendingReason, seconds: Int) -> String
    /// contract: slotFoods.retryOfflineA11y / retryUnreachableA11y — the same line for VoiceOver, without the
    /// countdown.
    func slotFoodRetryA11y(_ reason: PendingReason) -> String
    /// contract: slotFoods.trayComputing / trayToCompute — after the add screen's slot total, "+ 1 en calcul…".
    func slotTrayComputing(_ count: Int) -> String
    func slotTrayToCompute(_ count: Int) -> String
    // MARK: - Aujourd'hui
    //
    // contract: today.*, dayCard.* (2.10.0). Aujourd'hui in topic 1d's order: the date, one line with the
    // day's key figure, the four slot rows, then "Bilan du jour". Every number in these is already formatted
    // with `formatGroupedNumber`; the nutrient line texts and "Voir les N autres" come whole from Core
    // (`nutrientLine`, `cardLines`), which the vectors pin.

    /// contract: today.headerRemaining — "885 kcal restantes · 1 215 / 2 100".
    func todayHeaderRemaining(kcal: String, consumed: String, target: String) -> String
    /// contract: today.headerBeyond — "120 kcal au-delà · 2 220 / 2 100".
    func todayHeaderBeyond(kcal: String, consumed: String, target: String) -> String
    /// contract: today.headerConsumed — "1 215 kcal aujourd’hui", targets off.
    func todayHeaderConsumed(kcal: String) -> String
    /// contract: today.mealsHeader / summaryHeader — the two section labels.
    var todayMealsHeader: String { get }
    var todaySummaryHeader: String { get }
    /// contract: dayCard.ringRemaining / ringBeyond — the word under the ring's figure.
    var dayCardRingRemaining: String { get }
    var dayCardRingBeyond: String { get }
    /// contract: dayCard.ringA11yRemaining / ringA11yBeyond.
    func dayCardRingA11yRemaining(kcal: String, target: String) -> String
    func dayCardRingA11yBeyond(kcal: String, target: String) -> String
    /// contract: dayCard.consumed / consumedToday.
    var dayCardConsumed: String { get }
    var dayCardConsumedToday: String { get }
    /// contract: dayCard.openDetailA11y — the card, which opens Détail du jour.
    var dayCardOpenDetailA11y: String { get }

    // MARK: - Nutriments affichés
    //
    // contract: nutrientsShown.* (2.10.0). Réglages → Nutriments affichés (topic 1b, decision 11): tick and
    // reorder the nutrients the day card shows. With daily targets on, this list is the targets' watch list.

    /// contract: nutrientsShown.title — the screen title and the Réglages row that opens it.
    var nutrientsShownTitle: String { get }
    /// contract: nutrientsShown.subtitle — kcal is not in the list.
    var nutrientsShownSubtitle: String { get }
    /// contract: nutrientsShown.reset — back to the three macros.
    var nutrientsShownReset: String { get }
    /// contract: nutrientsShown.sectionChosen — fr `one` at 0 and 1, en `one` at exactly 1.
    func nutrientsShownChosen(_ count: Int) -> String
    /// contract: nutrientsShown.capBand — after the sixth ticked row.
    var nutrientsShownCapBand: String { get }
    /// contract: nutrientsShown.others — the unticked list.
    var nutrientsShownOthers: String { get }
    /// Client-authored, as Android's targets screen: the VoiceOver actions that reorder a ticked row.
    var nutrientsShownMoveUp: String { get }
    var nutrientsShownMoveDown: String { get }

    /// A food row's second line: "130 g · rôti". Client-composed from the quantity, its unit and
    /// `cookingMethod`, lower-cased; raw or no method shows the weight alone.
    func journalFoodDetail(quantity: Int, unit: String, method: String) -> String

    // MARK: - About
    //
    // contract: about.*, scope `app`. Three obligations meet on one screen — MPL-2.0 §3.2 (tell the
    // recipient of a binary what rights they have), the ODbL attribution the Open Food Facts data
    // carries, and the reachable privacy-policy URL both consoles demand before a listing is accepted.

    var aboutTitle: String { get }
    /// contract: about.version — `{version}` is the marketing version, substituted at the call site.
    func aboutVersion(_ version: String) -> String
    var aboutPrivacyTitle: String { get }
    var aboutPrivacySummary: String { get }
    /// contract: about.privacyNetwork — what keeps `aboutPrivacySummary` from reading as "nothing is
    /// ever sent", which would be false. Do not ship one without the other.
    var aboutPrivacyNetwork: String { get }
    /// Client-authored: what leaves the phone once a vault account exists (voice recordings, meal photos,
    /// the encrypted journal copy) and how long a capture is kept. Same wording as Android's
    /// `ABOUT_PRIVACY_VAULT`; a summary of the hosted policy's "Voice and Photo Capture and the Cloud
    /// Vault" section, and it must not say more than that section does.
    var aboutPrivacyVault: String { get }
    var aboutPrivacyLink: String { get }
    /// Client-authored: the card that gives the support address, after Privacy. The
    /// address itself is not copy and lives in `AboutView`. Same words as Android's `ABOUT_CONTACT_*`.
    var aboutContactTitle: String { get }
    var aboutContactBody: String { get }
    /// Shown under the address when no mail app took the link and the address went to the clipboard.
    var aboutContactCopied: String { get }
    var aboutSourcesTitle: String { get }
    /// Client-authored, ahead of the deck's `about.sourcesBody`: one credit per data source, worded as the
    /// website's reviewed credits are. Not a courtesy: each licence asks for it (see `AboutView`). Like
    /// every About paragraph marked "Markdown" here, it carries inline links, because the Open Database
    /// License and the Open Government Licence ask for a link to their text.
    var aboutSourcesIntro: String { get }
    /// Markdown, one paragraph per source.
    var aboutSources: [String] { get }
    /// The Open Government Licence and the Licence Ouverte both forbid suggesting an endorsement.
    var aboutSourcesNoEndorsement: String { get }
    var aboutLicenceTitle: String { get }
    /// Markdown. contract: about.licenceBody, with the licence name made a link.
    var aboutLicenceBody: String { get }
    /// Markdown, client-authored: the licence of the servers, which are not part of this binary.
    var aboutLicenceServers: String { get }
    var aboutSourceLink: String { get }
    var aboutThirdPartyTitle: String { get }
    /// Client-authored.
    var aboutThirdPartyIntro: String { get }
    /// Markdown, client-authored: the attribution CC BY 3.0 US asks for (author, title, source, licence
    /// link) and the one change made to the list.
    var aboutWordlistCredit: String { get }
    var aboutClose: String { get }

    // MARK: - Settings
    //
    // The language switcher and the server override used to share the About screen with the
    // licence/attribution/privacy obligations above; contract 2.1.0 split them into their own
    // screen so About and Settings are two distinct destinations (now the Réglages tab and its last row).

    /// contract: settings.title — the Réglages tab's navigation title (the tab label is `tabSettings`);
    /// About's row there reuses `aboutTitle`.
    var settingsTitle: String { get }

    // MARK: - Language switcher (Settings screen)
    //
    // contract: about.language* — the key namespace still says "about" (it predates the Settings
    // screen split and renaming it would be a contract change of its own), but the strings now
    // render on the Settings screen.

    var aboutLanguageTitle: String { get }
    var aboutLanguageAuto: String { get }
    var aboutLanguageFr: String { get }
    var aboutLanguageEn: String { get }

    // MARK: - Search

    /// contract: search.placeholderSingle. Not `search.placeholder` — that one advertises the
    /// sandbox's multi-term search; this app adds one food per tap.
    var searchPlaceholder: String { get }
    var searchNoResults: String { get }
    var searchProductBadge: String { get }
    /// contract: search.recipePrefix.
    var searchRecipePrefix: String { get }
    /// contract: search.recipeComponentCount — not pluralised in the source even in French, a
    /// recorded defect transcribed verbatim rather than quietly fixed here.
    var searchRecipeComponentCount: String { get }
    var searchSectionRecipes: String { get }
    var searchSectionIngredients: String { get }
    var searchSectionProducts: String { get }
    var searchCancel: String { get }

    // MARK: - Meal builder

    func mealSlotName(_ slot: MealSlot) -> String
    func recentsTitle(_ slot: MealSlot) -> String
    /// A Récents row: "200 mL", "130 g · rôti", in the food's own unit (its portion's, else grams).
    func recentDetail(quantity: Double, portionUnit: String?, method: String) -> String
    var saveAsDish: String { get }
    var dishNameField: String { get }
    func dishServings(_ count: Int) -> String
    var dishSave: String { get }
    func dishUpdate(_ name: String) -> String
    /// The add screen's "•••" menu (Saisie rapide, Enregistrer comme plat). Client-authored.
    var mealMenuA11y: String { get }
    func dishPartsUnit(servings: Int, parts: Double) -> String
    var deleteDish: String { get }
    func quickAddRow(_ kcal: Int) -> String
    var quickAddNote: String { get }
    var scanReport: String { get }
    var scanReportSent: String { get }
    var mealEmpty: String { get }
    /// contract: mealBuilder.analysing. Currently unused — kept for the reasons noted on `mealAnalyse`.
    var mealAnalysing: String { get }
    /// contract: mealBuilder.analyse — "Analyser le repas ({count} aliment{s})". Currently unused: the
    /// total recomputes itself in the background instead of behind a blocking tap. Kept because it is
    /// a shared-deck entry and a manual re-analyse affordance is the kind of thing that comes back.
    /// The plural rule is language-specific, not delegated to `pluralize`: what varies here is a bare
    /// suffix inside a sentence, not a whole word.
    func mealAnalyse(count: Int) -> String
    var mealRemove: String { get }
    /// Accessibility label for the expanded ingredient row's collapse chevron. App-only chrome.
    var collapse: String { get }
    /// Accessibility labels of the portion stepper's − and + buttons (Android: PORTION_DECREASE_A11Y,
    /// PORTION_INCREASE_A11Y).
    var portionDecrease: String { get }
    var portionIncrease: String { get }
    /// The open meal row's "OK": closes the row (and the keyboard, if the weight is being typed) and
    /// keeps what was set in it. App-only chrome; Android: ROW_CONFIRM, ROW_CONFIRM_A11Y.
    var rowConfirm: String { get }
    var rowConfirmA11y: String { get }
    /// Accessibility value of a meal row's header: whether the row is open (Android: ROW_EXPANDED,
    /// ROW_COLLAPSED, read as the state description).
    var rowExpanded: String { get }
    var rowCollapsed: String { get }
    /// contract: mealBuilder.quantity. Currently unused — the portion ladder's own summary line
    /// replaced the bare grams field this labelled. Kept because it is a shared-deck entry.
    var mealQuantity: String { get }
    /// contract: mealBuilder.cooking. The sandbox needs no such label — its method is implied by which
    /// drop-lane a card sits in, and this app has no lanes.
    var mealCooking: String { get }

    // MARK: - Add screen
    //
    // contract: addScreen.*, mealSlots.yesterday / usually / trayTitle (2.10.0). The add screen of the
    // meal-logging rework (topic 3, step 5): tiles, tabs while the field is empty, pills while typing, ★ and
    // "+" on each result, and the meal tray.

    var addTileBarcode: String { get }
    var addTilePhoto: String { get }
    var addTileDictate: String { get }
    /// contract: addScreen.vaultLine / vaultActivate — under the tiles while no vault is linked.
    var addVaultLine: String { get }
    var addVaultActivate: String { get }
    /// contract: addScreen.lockedA11y — the accessibility value of a locked tile.
    var addLockedA11y: String { get }
    var addTabRecents: String { get }
    var addTabFavourites: String { get }
    var addTabDishes: String { get }
    var addPillAll: String { get }
    var addPillDishes: String { get }
    var addPillFoods: String { get }
    /// contract: addScreen.pillProducts — "Vendu en magasin", the third pill.
    var addPillProducts: String { get }
    /// contract: addScreen.seeAllProducts — the last row of Tout's "Vendu en magasin" section (T3).
    func addSeeAllProducts(_ count: Int) -> String
    /// contract: addScreen.pillA11y — "Aliments, 8 résultats".
    func addPillA11y(_ filter: String, count: Int) -> String
    var addSectionOnPhone: String { get }
    var addSectionCatalogue: String { get }
    /// contract: addScreen.yourPortion — "125 g · votre portion" on a favourite.
    var addYourPortion: String { get }
    /// contract: addScreen.addA11y / addedA11y — a result's "+", and its tick once added.
    func addA11y(_ name: String) -> String
    func addedA11y(_ name: String) -> String
    /// contract: addScreen.favouriteAdd / favouriteRemove — the ★, empty and filled. Replace "Épingler".
    var addFavouriteAdd: String { get }
    var addFavouriteRemove: String { get }
    /// Client-authored: the Favoris tab before anything is starred.
    var addFavouritesEmpty: String { get }
    /// contract: addScreen.menuQuickAdd / quickAddField — the "•••" menu's quick add, and its one field.
    var addMenuQuickAdd: String { get }
    /// Client-authored: the field's clear button, distinct from the bar's "Annuler".
    var addClearSearchA11y: String { get }
    var addQuickAddField: String { get }
    /// contract: addScreen.traySummary — the collapsed tray's first line, "Déjeuner · 1 aliment".
    func addTraySummary(_ slot: MealSlot, count: Int) -> String
    /// contract: addScreen.trayFoods — under the pulled-up tray's title, "4 aliments".
    func addTrayFoods(_ count: Int) -> String
    var addTrayExpandA11y: String { get }
    var addTrayCollapse: String { get }
    var addMealTotal: String { get }
    /// contract: addScreen.close — the add screen's top-left button: every add is already saved.
    var addClose: String { get }
    /// contract: addScreen.done — the collapsed tray's button: closes the add screen.
    var addDone: String { get }
    /// contract: addScreen.lastAdded — the accessibility label of the slot bar's strip.
    var addLastAdded: String { get }
    /// contract: addScreen.dishDiscard* — leaving dish mode with foods not saved in the dish.
    var dishDiscardTitle: String { get }
    var dishDiscardBody: String { get }
    var dishDiscardConfirm: String { get }
    var dishDiscardKeep: String { get }
    /// contract: mealSlots.yesterday — the Récents tab's first section, "Hier au déjeuner".
    func recentsYesterday(_ slot: MealSlot) -> String
    /// contract: mealSlots.trayTitle — the pulled-up tray's title, "Mon déjeuner".
    func trayTitle(_ slot: MealSlot) -> String

    // MARK: - Cooking methods
    //
    // contract: cookingMethods.*, keyed by the same ids as PnCooking.methods in the design tokens.

    /// `cookingMethods.cookedGeneric` covers a method id the token set does not know, reachable
    /// because the API may return one — showing the raw id would leak an untranslated identifier.
    func cookingMethod(_ id: String) -> String

    // MARK: - Nutrients
    //
    // contract: nutrients.*

    var nutrientEnergy: String { get }
    var nutrientProtein: String { get }
    var nutrientCarbs: String { get }
    var nutrientFat: String { get }
    /// contract: nutrients.proteinAbbr — compact per-ingredient row, "P: 12.0 g".
    var nutrientProteinAbbr: String { get }
    /// contract: nutrients.carbsAbbr.
    var nutrientCarbsAbbr: String { get }
    /// contract: nutrients.fatAbbr.
    var nutrientFatAbbr: String { get }

    // MARK: - Results

    /// contract: results.total
    var resultsTotal: String { get }
    /// contract: results.edit. Currently unused — kept for the same reason as `mealQuantity`.
    var resultsEdit: String { get }
    /// contract: results.unavailable — shown when `available` is false. Must NOT be replaced by zeros.
    var resultsUnavailable: String { get }
    /// Client-authored: the meal total when no row could be computed — unknown, never "0 kcal".
    var resultsTotalUnknown: String { get }
    /// contract: results.rowSummary — "{quantity} {unit} · {method} · pesé {state}". `quantity` goes
    /// through `formatNumber` in the active language, not a locale formatter — the corpus rule.
    func resultsRowSummary(quantity: Double, unit: String, method: String, state: String) -> String

    // MARK: - Measured state
    //
    // contract: measuredState.*

    func measuredState(_ id: String) -> String
    /// contract: measuredState.beforeLong — paired with 🌿, per the deck's own context note.
    var measuredBeforeLong: String { get }
    /// contract: measuredState.afterLong — paired with 🍽️.
    var measuredAfterLong: String { get }
    /// contract: ingredientCard.weighedLabel — the French source carries a non-breaking space before
    /// the colon (French typography); the English translation does not, since that convention is
    /// French-specific.
    var weighedLabel: String { get }
    var weighedGroupAria: String { get }
    /// contract: ingredientCard.weighedInline — "(pesé {when} cuisson)", shown inside the collapsed
    /// method pill. `when` comes from `measuredWhen`.
    func weighedInline(_ when: String) -> String
    /// contract: measuredState.before / .after — the short forms, used only by `weighedInline`.
    func measuredWhen(_ state: String) -> String
    var changeCooking: String { get }
    /// contract: ingredientCard.report — discreet footer link opening the feedback dialog.
    var ingredientReport: String { get }
    var ingredientReportAria: String { get }

    // MARK: - Feedback
    //
    // contract: feedback.*. Category and error labels are not here: they travel with their own code in
    // `FeedbackCatalog`, which stays French-only — see that type for why.

    var feedbackTitle: String { get }
    var feedbackIntro: String { get }
    /// contract: feedback.referenceWeight — current-value hint shown beside the form.
    var feedbackReferenceWeight: String { get }
    var feedbackDisplayUnit: String { get }
    var feedbackUnits: String { get }
    var feedbackComment: String { get }
    /// contract: feedback.add — adds one correction to the pending list.
    var feedbackAdd: String { get }
    var feedbackRemoveCorrection: String { get }
    var feedbackSubmit: String { get }
    var feedbackSubmitting: String { get }
    var feedbackSuccess: String { get }
    var feedbackFailure: String { get }
    var feedbackClose: String { get }
    var feedbackUnitAria: String { get }

    // Feedback form: current data and per-field help (client-authored)
    var feedbackPendingTitle: String { get }
    var feedbackCurrentDataTitle: String { get }
    var feedbackCurrentDataLoading: String { get }
    var feedbackCorrectValue: String { get }
    func feedbackCurrent(_ value: String) -> String
    func feedbackHelp(_ code: String) -> String?
    var feedbackTechIngredient: String { get }
    var feedbackTechCooking: String { get }
    var feedbackTechMeasured: String { get }
    var feedbackTechEatability: String { get }
    var feedbackTechYields: String { get }
    var feedbackTechYieldNone: String { get }
    var feedbackTechReferenceWeight: String { get }
    var feedbackTechUnits: String { get }
    var feedbackTechFoodGroup: String { get }
    var feedbackTechPer100: String { get }
    func feedbackEatability(raw: Bool?, cooked: Bool?) -> String?
    func feedbackMeasuredState(_ state: String) -> String

    // MARK: - Barcode scan
    //
    // Client-authored, not yet in contract/data/strings/fr.json — no scan/camera/barcode keys exist in
    // the shared deck yet.

    var scanBarcodeButton: String { get }
    var scanExplainerTitle: String { get }
    var scanExplainerBody: String { get }
    var scanExplainerContinue: String { get }
    var scanExplainerNotNow: String { get }
    var scanSettingsTitle: String { get }
    var scanSettingsBody: String { get }
    var scanSettingsOpenSettings: String { get }
    var scanLookingUp: String { get }
    var scanNotFoundTitle: String { get }
    var scanNotFound: String { get }
    var scanErrorTitle: String { get }
    var scanUnavailableTitle: String { get }
    var scanUnavailable: String { get }

    // MARK: - Cooking method picker — yield hint
    //
    // Client-authored, not yet in contract/data/strings/fr.json. Explains why the weight moves when a
    // different cooking method is chosen.

    /// `display` is the ratio, already formatted in the active language; `heavier` is whether the food
    /// gains weight (true, e.g. rice absorbing water) or loses it (false, e.g. grilled meat).
    func yieldHint(display: String, heavier: Bool) -> String

    // MARK: - Errors

    /// contract: errors.prefix — "Erreur : {message}" / "Error: {message}".
    func error(_ message: String) -> String
    /// Client-authored: why a request to the nutrition API failed, worded to follow `error`'s prefix.
    /// The same wording as the Android app.
    func apiError(_ failure: ApiError) -> String
    /// contract: errors.retry
    var retry: String { get }

    // MARK: - Voice capture (client-authored; the recognition endpoint is not in contracts 2.0.0)

    /// After a save on the recognition screen; and when its "Revenir au serveur officiel" could not remove the key.
    var recognitionSaved: String { get }
    var recognitionClearFailed: String { get }

    // MARK: - Servers (Settings › Serveurs)
    //
    // contract: servers.*, scope `app` (contracts 2.26.0). One "Serveurs" card at the root of Settings opens the
    // list of servers (nutrition data, vault, recognition), and the nutrition and recognition screens. Several of
    // these were app-only strings until that contract. RecognitionNoticeTests keeps them equal to the deck.

    /// contract: servers.title
    var serversTitle: String { get }
    /// contract: servers.summaryOfficial / summaryCustom / summaryWhat
    var serversSummaryOfficial: String { get }
    var serversSummaryCustom: String { get }
    var serversSummaryWhat: String { get }
    /// contract: servers.nutritionTitle / nutritionSubtitle / nutritionBody
    var serversNutritionTitle: String { get }
    var serversNutritionSubtitle: String { get }
    var serversNutritionBody: String { get }
    /// contract: servers.recognitionTitle / recognitionSubtitle
    var serversRecognitionTitle: String { get }
    var serversRecognitionSubtitle: String { get }
    /// contract: servers.vaultSubtitle — under `vaultTitle` in the list.
    var serversVaultSubtitle: String { get }
    /// contract: servers.statusOfficial / statusCustom / statusVaultOff / statusVaultOn / statusVaultLocked. The
    /// recognition row without a vault reuses `addLockedA11y`.
    var serversStatusOfficial: String { get }
    var serversStatusCustom: String { get }
    var serversStatusVaultOff: String { get }
    var serversStatusVaultOn: String { get }
    var serversStatusVaultLocked: String { get }
    /// contract: servers.activateVault — under `addVaultLine` at the top of the recognition screen.
    var serversActivateVault: String { get }
    /// contract: servers.howTitle / howStep1 / howStep2 / howStep3
    var serversHowTitle: String { get }
    var serversHowStep1: String { get }
    var serversHowStep2: String { get }
    var serversHowStep3: String { get }
    /// contract: servers.cardFrom — "{server}" is the host of the recognition address, as in `serverNoticeFromTemplate`.
    var serversCardFromTemplate: String { get }
    /// contract: servers.otherServer / otherServerHint / otherServerHintNutrition
    var serversOtherServer: String { get }
    var serversOtherServerHint: String { get }
    var serversOtherServerHintNutrition: String { get }
    /// contract: servers.ownServerTrustHint
    var serversOwnServerTrustHint: String { get }
    /// contract: servers.addressLabel / apiKeyLabel / keyKeepHint
    var serversAddressLabel: String { get }
    var serversApiKeyLabel: String { get }
    var serversKeyKeepHint: String { get }
    /// contract: servers.save / useAddress / backToOfficial
    var serversSave: String { get }
    var serversUseAddress: String { get }
    var serversBackToOfficial: String { get }
    /// contract: servers.addressInvalid (recognition, https only) / addressInvalidNutrition
    var serversAddressInvalid: String { get }
    var serversAddressInvalidNutrition: String { get }
    /// contract: servers.keySaveFailed. servers.keyRequiredForNewHost is not used since contract 2.26.1: a save to
    /// another host drops the stored key instead of asking for it (`recognitionKeyOnSave`).
    var serversKeySaveFailed: String { get }

    // MARK: - Recognition notice
    //
    // contract: recognitionNotice.title, scope `app`. Titles the `recognitionClosedBody` dialog. The notice's
    // body, short line and info button were deprecated in contracts 2.25.0: what a server is now comes from
    // that server, as its messages (`serverNotice*`) and its card (`recognitionServerAbout*`).

    /// contract: recognitionNotice.title
    var recognitionNoticeTitle: String { get }
    /// contract: recognitionClosed.body — the recognition server does not take this account's
    /// captures: shown instead of recording or photographing, and on a capture row it refused. Its path ends
    /// on `tabSettings` › `serversTitle` › `serversRecognitionTitle`.
    var recognitionClosedBody: String { get }

    // MARK: - Server messages and server card
    //
    // contract: serverNotice.*, openLink.* and recognitionServer.{aboutTitle,privacyPolicy,version}, scope
    // `app`. Only these labels are the app's: a message's title, body and link, and the card's fields, come
    // from the recognition server. Templates keep the deck's placeholders, filled by the functions below.

    /// contract: serverNotice.from — "{server}" is the host of the address set in Settings.
    var serverNoticeFromTemplate: String { get }
    /// contract: serverNotice.readMore
    var serverNoticeReadMore: String { get }
    /// contract: serverNotice.showLess
    var serverNoticeShowLess: String { get }
    /// contract: serverNotice.dismiss
    var serverNoticeDismiss: String { get }
    /// contract: serverNotice.learnMore
    var serverNoticeLearnMore: String { get }
    /// contract: openLink.title
    var openLinkTitle: String { get }
    /// contract: openLink.body — "{server}" as in `serverNoticeFromTemplate`; the full address follows it.
    var openLinkBodyTemplate: String { get }
    /// contract: openLink.cancel
    var openLinkCancel: String { get }
    /// contract: openLink.open
    var openLinkOpen: String { get }
    /// contract: recognitionServer.aboutTitle
    var recognitionServerAboutTitle: String { get }
    /// contract: recognitionServer.privacyPolicy
    var recognitionServerPrivacyPolicy: String { get }
    /// contract: recognitionServer.version — "{version}" is the server's own version, as it gives it.
    var recognitionServerVersionTemplate: String { get }


    // MARK: - Cloud vault (client-authored; the vault is not in contracts 2.0.0)

    /// contract: vault.title (contracts 2.26.0) — the vault screen, its Settings card and its row in Serveurs.
    var vaultTitle: String { get }
    /// The Réglages vault card: what is kept, that it is optional, that no e-mail is needed (Android's copy).
    var vaultIntro: String { get }
    /// The vault card's button, "Ouvrir" as on Android.
    var vaultOpen: String { get }
    var vaultServerLabel: String { get }
    var vaultCheckServer: String { get }
    var vaultRegistrationClosed: String { get }
    var vaultUsernameLabel: String { get }
    var vaultPassphraseLabel: String { get }
    var vaultPassphraseConfirmLabel: String { get }
    var vaultPassphraseHint: String { get }
    var vaultCreateAccount: String { get }
    var vaultLogin: String { get }
    var vaultRecoveryTitle: String { get }
    var vaultRecoveryBody: String { get }
    var vaultRecoveryCopy: String { get }
    var vaultRecoveryCopied: String { get }
    var vaultRecoveryContinue: String { get }
    var vaultLogout: String { get }
    var vaultLogoutUnreached: String { get }
    var vaultDeleteAccount: String { get }
    var vaultDeleteBody: String { get }
    var vaultDeleteConfirm: String { get }
    var vaultCancel: String { get }
    var vaultErrInvalidServer: String { get }
    var vaultErrNotAVault: String { get }
    var vaultErrOffline: String { get }
    var vaultErrInvalidUsername: String { get }
    var vaultErrPassphraseShort: String { get }
    var vaultErrPassphraseMismatch: String { get }
    var vaultErrUsernameTaken: String { get }
    var vaultErrRegistrationClosed: String { get }
    var vaultErrInvalidCredentials: String { get }
    var vaultErrUnsafeKdf: String { get }
    var vaultErrKeyring: String { get }
    var vaultErrServer: String { get }
    var vaultErrKeychain: String { get }
    var vaultErrCrypto: String { get }
    func vaultServerFound(_ name: String) -> String
    func vaultSignedInAs(_ username: String, host: String) -> String
    func vaultErrTooManyAttempts(_ seconds: Int?) -> String
    var vaultHeroTitle: String { get }
    var vaultBenefitSync: String { get }
    /// contract: vault.transferHint / transferHintOne and vault.synced / syncedOne: `meals` is `journalMealCount`, the
    /// journal's meals (one per day and slot), never its record count.
    func vaultTransferHint(_ meals: Int) -> String
    var vaultSyncing: String { get }
    func vaultSynced(_ meals: Int) -> String
    var vaultSyncOffline: String { get }
    var vaultSyncFull: String { get }
    var vaultSyncFailed: String { get }
    var vaultSyncNow: String { get }
    var vaultBenefitVoice: String { get }
    var vaultBenefitPrivate: String { get }
    func vaultOfficialServer(_ host: String) -> String
    var vaultAdvanced: String { get }
    var vaultAdvancedHint: String { get }
    var vaultCreateVault: String { get }
    var vaultGeneratedHint: String { get }
    var vaultOwnPassphrase: String { get }
    var vaultGeneratePassphrase: String { get }
    var vaultRecoveryKeyLabel: String { get }
    var vaultKitShare: String { get }
    func vaultKitText(host: String, username: String, passphrase: String?, recoveryKey: String) -> String
    var vaultConnecting: String { get }
    var vaultRetry: String { get }
    var journalVaultCardTitle: String { get }
    var journalVaultCardBody: String { get }
    var journalVaultCardAction: String { get }
    var journalVaultCardLater: String { get }
    /// The vault screen's line naming the web viewer (`JournalViewer`) for a computer, for an account on the
    /// official vault; `address` is the viewer's address without its scheme.
    func vaultViewerOnComputer(_ address: String) -> String
    /// The button under it, which shares the viewer's link so the person can open it on a computer.
    var vaultViewerSend: String { get }
    /// The message shared with the link (`journalViewerShareText`).
    var vaultViewerShareMessage: String { get }

    // Vault account security
    var vaultLockReason: String { get }
    var vaultLockEnableReason: String { get }
    var vaultLockPasscode: String { get }
    var vaultLockedTitle: String { get }
    var vaultLockedBody: String { get }
    var vaultUnlock: String { get }
    var vaultSessionTitle: String { get }
    func vaultLockToggle(_ biometry: String) -> String
    var vaultTimeoutLabel: String { get }
    func vaultTimeoutOption(_ timeout: VaultSessionTimeout) -> String
    var vaultTimeoutActionLabel: String { get }
    func vaultTimeoutAction(_ action: VaultTimeoutAction) -> String
    var vaultSessionHint: String { get }
    var vaultSessionHintLock: String { get }
    var vaultDevicesTitle: String { get }
    var vaultDevices: String { get }
    var vaultDevicesHint: String { get }
    var vaultDevicesEmpty: String { get }
    var vaultDeviceUnnamed: String { get }
    func vaultDeviceLinked(_ date: String) -> String
    var vaultThisDevice: String { get }
    var vaultRevoke: String { get }
    func vaultRevokeTitle(_ label: String) -> String
    var vaultRevokeBody: String { get }
    var vaultOtherOptions: String { get }
    var vaultFingerprintTitle: String { get }
    var vaultFingerprintExplanation: String { get }
    var vaultChangePassphraseTitle: String { get }
    var vaultNewPassphrase: String { get }
    var vaultTwoFactorTitle: String { get }
    var vaultTwoFactorOff: String { get }
    var vaultTwoFactorIntro: String { get }
    var vaultTwoFactorStart: String { get }
    var vaultTwoFactorSetupTitle: String { get }
    var vaultTwoFactorSetupBody: String { get }
    var vaultTwoFactorOpenApp: String { get }
    var vaultTwoFactorQR: String { get }
    var vaultTwoFactorManual: String { get }
    var vaultTwoFactorCodeLabel: String { get }
    var vaultTwoFactorConfirm: String { get }
    var vaultTwoFactorOn: String { get }
    func vaultTwoFactorOnBody(_ recoveryCodesLeft: Int) -> String
    var vaultTwoFactorCodeOrRecovery: String { get }
    var vaultTwoFactorDisable: String { get }
    var vaultTwoFactorLoginHint: String { get }
    var vaultRecoveryCodesTitle: String { get }
    var vaultRecoveryCodesBody: String { get }
    var vaultRecoveryCodesDone: String { get }
    func vaultRecoveryCodesText(_ codes: [String]) -> String
    var vaultCopy: String { get }
    var vaultCopied: String { get }
    var vaultErrInvalidTwoFactor: String { get }
    var vaultErrKeyringConflict: String { get }
    var vaultErrNoPassphrase: String { get }
    var vaultErrTwoFactorChanged: String { get }
    var vaultErrDeviceRevoked: String { get }
    var vaultErrTwoFactorRequired: String { get }

    // Fingerprint phrase vs passphrase
    var vaultFingerprintNotPassphrase: String { get }

    // Emergency kit: must be saved before finishing
    var vaultKitShared: String { get }
    var vaultKitCannotShowAgain: String { get }
    var vaultKitSaveFirst: String { get }
    func vaultKitWordPrompt(_ position: Int) -> String
    var vaultKitWholePrompt: String { get }
    var vaultKitWordWrong: String { get }

    // Reset a forgotten passphrase from a linked device
    var vaultPassphraseChoiceGenerated: String { get }
    var vaultPassphraseChoiceOwn: String { get }
    var vaultResetIntro: String { get }
    var vaultResetEffects: [String] { get }
    var vaultResetTwoFactorHint: String { get }
    var vaultResetConfirm: String { get }
    var vaultResetReason: String { get }
    var vaultResetNeedsPasscode: String { get }
    var vaultResetAuthFailed: String { get }
    var vaultResetDoneTitle: String { get }
    func vaultResetDoneBody(_ revokedDevices: Int) -> String
    var vaultResetFinish: String { get }

    var voiceRetryLookup: String { get }
    var voiceStorageUnavailable: String { get }
    var voiceMicExplainerTitle: String { get }
    var voiceMicExplainerBody: String { get }
    var voiceMicExplainerContinue: String { get }
    var voiceMicDeniedTitle: String { get }
    var voiceMicDeniedBody: String { get }
    var voiceMicFailed: String { get }
    var voiceSaveFailed: String { get }
    var voiceStatusPendingUpload: String { get }
    var voiceStatusQueued: String { get }
    var voiceStatusTranscribing: String { get }
    var voiceStatusExtracting: String { get }
    var voiceStatusFailed: String { get }
    var voiceStatusInProgress: String { get }
    var voicePendingOffline: String { get }
    var voiceSendNow: String { get }
    var voiceRetry: String { get }
    var voiceOpen: String { get }
    var voiceRefresh: String { get }
    var voiceDismiss: String { get }
    /// A capture row's title: what was captured and where its analysis stands, with the time it was taken
    /// ("Dictée en cours d’analyse · 12:40"). The row is about the processing, not a meal.
    func journalCaptureTitle(isPhoto: Bool, stage: CaptureRowStage, time: String) -> String
    /// Deleting a capture from its row (swipe, or the VoiceOver action): the question, why it matters, and the
    /// confirming button. Android's `VOICE_DELETE_TITLE`, `voiceDeleteBody`, `VOICE_DELETE_CONFIRM`.
    var voiceDeleteTitle: String { get }
    func voiceDeleteBody(hasAudio: Bool, ready: Bool) -> String
    var voiceDeleteConfirm: String { get }
    var photoStart: String { get }
    /// A tap on Photo or Dicter without a vault: the one sentence that says why, with "Activer"
    /// (`journalVaultCardAction`).
    var captureVaultTitle: String { get }
    var captureVaultBody: String { get }
    /// Shown before the first meal photo, like `voiceMicExplainerBody` before the first recording: the
    /// photo leaves the phone for the recognition server, and the person is told so first.
    var photoExplainerTitle: String { get }
    var photoExplainerBody: String { get }
    var photoTake: String { get }
    var photoChoose: String { get }
    var photoSaveFailed: String { get }
    var photoCameraDeniedTitle: String { get }
    var photoCameraDeniedBody: String { get }
    var photoDescriptionTitle: String { get }
    var dictationAnalyzing: String { get }
    var dictationAnalyzingDetail: String { get }
    var dictationSavedOffline: String { get }
    var dictationFailed: String { get }
    var dictationNothing: String { get }
    var dictationReview: String { get }
    func dictationSkipped(added: Int, names: String) -> String
    /// The dictation panel (contract `dictation`): Dicter opens it, the ring counts up to 60 s, and
    /// "Arrêter et envoyer" or 60 s stops the clip behind a 5 s "Dictée envoyée · Annuler".
    func dictationPanelTitle(_ slot: MealSlot) -> String
    var dictationHint: String { get }
    /// Replaces `dictationHint` from 50 s, in amber.
    var dictationHintLimit: String { get }
    func dictationSeconds(_ seconds: Int) -> String
    func dictationOfLimit(_ limit: Int) -> String
    /// Replaces `dictationOfLimit` from 50 s, in amber.
    func dictationRemaining(_ seconds: Int) -> String
    /// The ring's accessibility value, read on demand.
    func dictationTimeA11y(_ seconds: Int, of limit: Int) -> String
    /// Announced once, at 50 s.
    func dictationRemainingA11y(_ seconds: Int) -> String
    var dictationSend: String { get }
    var dictationErase: String { get }
    var dictationEraseA11y: String { get }
    /// "Effacer" from 10 s of recording asks once first.
    var dictationEraseConfirmTitle: String { get }
    var dictationEraseConfirmBody: String { get }
    var dictationEraseKeep: String { get }
    /// The snackbar after a stop, 5 s with `slotFoodUndo`; the clip is uploaded when it closes.
    var dictationSent: String { get }
    /// The snackbar after "Effacer", no undo.
    var dictationErased: String { get }
    var voiceApiKeyRefused: String { get }
    var voiceExpiredKept: String { get }
    var voiceGoneKept: String { get }
    var voiceFailedKept: String { get }
    var voiceUnrecoverable: String { get }
    var voiceReviewTitle: String { get }
    var voiceTranscriptTitle: String { get }
    var voiceSkipItem: String { get }
    var voiceNoCandidates: String { get }
    var voiceAddToMeal: String { get }
    var voiceImporting: String { get }
    var voiceSkippedTitle: String { get }
    var voiceNothingImported: String { get }
    var voiceContinue: String { get }
    var voiceReasonNoCandidate: String { get }
    var voiceReasonUnknown: String { get }
    var voiceReasonNotBuildable: String { get }
    var voiceReasonLookupFailed: String { get }
    func voiceReadyItems(_ count: Int) -> String
    func voiceSkippedItem(_ text: String, reason: String) -> String
}

extension AppStrings {
    /// What to show for a failed request, in this language: the message `error` then prefixes. An
    /// `ApiError` is worded by `apiError`. Anything else keeps its own description, which no copy
    /// exists for.
    func failureText(_ failure: any Error) -> String {
        (failure as? ApiError).map(apiError) ?? "\(failure)"
    }

    /// One line of an empty slot's offer: "Comme hier midi" or "Comme hier soir" when the slot offers
    /// yesterday's lunch and dinner, else "J'ai mangé la même chose qu'hier".
    func slotFoodYesterdayOffer(_ offer: YesterdayOffer) -> String {
        guard offer.namesSource else { return slotFoodSameAsYesterday }
        return offer.source == .dinner ? slotFoodSameAsLastNight : slotFoodSameAsYesterdayLunch
    }

    /// "Message de recognition.pocketnutrition.org".
    func serverNoticeFrom(_ host: String) -> String {
        serverNoticeFromTemplate.replacingOccurrences(of: "{server}", with: host)
    }

    /// The link confirmation's text, naming the server the link came from.
    func openLinkBody(_ host: String) -> String {
        openLinkBodyTemplate.replacingOccurrences(of: "{server}", with: host)
    }

    /// "Présenté par recognition.pocketnutrition.org".
    func serversCardFrom(_ host: String) -> String {
        serversCardFromTemplate.replacingOccurrences(of: "{server}", with: host)
    }

    /// "Version 2026.12.3".
    func recognitionServerVersion(_ version: String) -> String {
        recognitionServerVersionTemplate.replacingOccurrences(of: "{version}", with: version)
    }
}

/// Resolves `AppStrings` to whatever `LanguageSettings` says is active right now. Re-resolved on
/// every read — like `LanguageSettings.shared.effective` itself, this is never cached, so a call
/// site's very next read reflects a switch made a moment ago.
enum Strings {
    @MainActor
    static var active: any AppStrings {
        LanguageSettings.shared.effective == "en" ? EnStrings() : FrStrings()
    }
}

// MARK: - Daily targets
//
// Client-authored (spec 05 §7): no deck entries exist yet, so both languages are written here, candidates for
// the deck's `app` scope. The tone is information, not judgement: no "bad day", no streaks, nothing red.

protocol TargetsStrings {
    var targetsPreviewToggle: String { get }
    var targetsPreviewBody: String { get }
    var targetsTitle: String { get }
    var targetsSetMine: String { get }
    var targetsEditAnswers: String { get }
    var targetsScreenTitle: String { get }
    var targetsExplanationTitle: String { get }
    var targetsNeedConnection: String { get }
    var targetsNotMedicalAdvice: String { get }
    func targetsUnsupported(_ reason: UnsupportedTargetReason) -> String
    var targetsNoProfile: String { get }

    // Questionnaire
    var qSkip: String { get }
    var qNext: String { get }
    var qBack: String { get }
    var qSave: String { get }
    func qStep(_ index: Int, of total: Int) -> String
    var qBirthYear: String { get }
    var qBody: String { get }
    var qHeight: String { get }
    var qWeight: String { get }
    var qHeightNote: String { get }
    var qBasis: String { get }
    var qBasisNote: String { get }
    func basisName(_ basis: CalculationBasis) -> String
    var qPostmenopausal: String { get }
    var qYes: String { get }
    var qNo: String { get }
    var qSituation: String { get }
    var qSituationFemaleOnly: String { get }
    func situationName(_ situation: TargetSituation) -> String
    var qTrimester: String { get }
    func trimesterName(_ trimester: Int) -> String
    var qLactation: String { get }
    func lactationName(_ period: LactationPeriod) -> String
    var qActivity: String { get }
    func activityName(_ level: ActivityLevel) -> String
    func activityExample(_ level: ActivityLevel) -> String
    var qPreview: String { get }
    /// Under "Vos objectifs", above the targets the answers give (Android's `previewBody`).
    var qPreviewBody: String { get }

    // Targets screen
    var presetTitle: String { get }
    func presetName(_ preset: String) -> String
    var presetMedicalBanner: String { get }
    var presetMedicalAction: String { get }
    var watchShown: String { get }
    var watchHidden: String { get }
    var targetKindGoal: String { get }
    var targetKindRange: String { get }
    var targetKindLimit: String { get }
    var targetKindNone: String { get }
    var targetEdit: String { get }
    var targetReset: String { get }
    var targetResetAll: String { get }
    var targetOverridden: String { get }
    var targetMin: String { get }
    var targetMax: String { get }
    var targetCancel: String { get }
    var targetEditHint: String { get }

    // Rings, day, week, trends
    var ringLimit: String { get }
    func ringUsual(_ value: String) -> String
    func coverage(_ known: Int, of total: Int) -> String
    var dayDetailTitle: String { get }
    var groupMacros: String { get }
    var groupFats: String { get }
    var groupMinerals: String { get }
    var groupVitamins: String { get }
    func statusName(_ status: ProgressStatus) -> String
    func aboveUpperLimit(_ value: String) -> String
    var topContributors: String { get }
    var readWeekly: String { get }
    var unknownValue: String { get }
    var targetLabel: String { get }
    var weekTitle: String { get }
    func weekDaysWithData(_ count: Int) -> String
    var trendsTitle: String { get }
    func trendRange(_ days: Int) -> String
    var trendTarget: String { get }
    var trendTotal: String { get }
    func nutrientName(_ key: String) -> String
    var saltName: String { get }
    /// contract: nutrients.saturatedFatShort — on the day card's lines and in Nutriments affichés.
    var saturatedFatShortName: String { get }

    // Explanation
    func valueKindName(_ kind: String) -> String
    var explanationSources: String { get }
    var explanationInputs: String { get }
    func explanationAge(_ age: Int, band: String) -> String
    func explanationPal(_ pal: String) -> String
    func explanationWeight(_ kg: String) -> String
    func explanationBasis(_ basis: CalculationBasis) -> String
    func explanationSituation(_ text: String) -> String
    var explanationChoicesTitle: String { get }
    var explanationChoices: [String] { get }
    func explanationProfileUpdated(_ date: String) -> String
    var explanationOverriddenNote: String { get }
    func ageBandLabel(from: Int, to: Int?) -> String

    // Weight
    var weightTitle: String { get }
    var weightLog: String { get }
    var weightKg: String { get }
    var weightDate: String { get }
    var weightSave: String { get }
    var weightEntries: String { get }
    var weightNone: String { get }
    var weightTrend: String { get }
    var weightMean: String { get }
}

/// The four activity levels of the questionnaire, with EFSA's PAL values (spec 05 §4, an allowed constant).
enum ActivityLevel: CaseIterable {
    case sedentary, moderate, active, veryActive

    var pal: Double {
        switch self {
        case .sedentary: 1.4
        case .moderate: 1.6
        case .active: 1.8
        case .veryActive: 2.0
        }
    }
}
