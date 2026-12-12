// SPDX-License-Identifier: MPL-2.0

import PocketNutritionCore

/// English copy, added in contract 2.0.0. See `AppStrings` for where every entry comes from — the
/// contract-sourced ones are hand-translated against the French value and its `context` note, not
/// machine-translated.
struct EnStrings: AppStrings {

    let brand = "Pocket Nutrition"

    let journalTitle = "My journal"
    let journalEmpty = "No meals logged yet"
    let journalAdd = "Add a meal"
    let journalDelete = "Delete"
    let journalPrivacy = "Your meals are stored on this device. With a vault account, an encrypted copy is kept there too."
    let journalWaysTitle = "Four ways to add a meal"
    let journalWaySearch = "Search"
    let journalWaySearchDetail = "Type a food, or several at once."
    let journalWayVoice = "Dictate"
    let journalWayVoiceDetail = "Say what you ate; this goes through your vault."
    let journalWayPhoto = "Photograph"
    let journalWayPhotoDetail = "Take a photo of your plate; this also goes through your vault."
    let journalWayBarcode = "Scan a barcode"
    let journalWayBarcodeDetail = "Point the camera at a packaged product’s code."

    let tabToday = "Today"
    let tabJournal = "Journal"
    let tabDishes = "My dishes"
    let tabSettings = "Settings"
    let todayTitle = "Today"
    let dishesEmptyTitle = "No dishes yet"

    let dishesTitle = "My dishes"
    let dishesFilterPlaceholder = "Search my dishes"
    func dishesIngredients(_ count: Int) -> String { "\(count) ingredient\(count == 1 ? "" : "s")" }
    let dishesPerPortion = "per portion"
    let dishesKcalPerPortion = "kcal per portion"
    let dishesNew = "New dish"
    let dishesEmptyAction = "Create a dish"
    let dishesRenameA11y = "Rename the dish"
    let dishesServingsLabel = "Makes"
    func dishesServings(_ count: Int) -> String { "\(count) portion\(count == 1 ? "" : "s")" }
    let dishesIngredientsHeader = "Ingredients"
    let dishesAddIngredient = "Add an ingredient"
    let dishesChooseOtherMeal = "Choose another meal"
    let dishesDuplicate = "Duplicate"
    func dishesDuplicateName(_ name: String) -> String { "\(name) (copy)" }
    let dishesDelete = "Delete"
    func dishesDeleteConfirm(_ name: String) -> String { "Delete “\(name)”?" }
    let dishesDeleteBody = "The dish is removed from this phone. Meals already logged do not change."
    let addSaveDish = "Save the dish"
    let dishesToCheck = "Check this"

    let dishesMenuA11y = "My dishes options"
    let dishMenuA11y = "Dish options"
    let dishFileExport = "Export my dishes"
    let dishFileImport = "Import dishes"
    let dishFileNameTemplate = "My dishes {date}.pndishes"
    func dishFileSummaryDishes(_ count: Int) -> String { count == 1 ? "1 dish" : "\(count) dishes" }
    func dishFileSummaryFavourites(_ count: Int) -> String { count == 1 ? "1 favorite" : "\(count) favorites" }
    let dishFileAlreadyHere = "Already in your dishes"
    let dishFileRecalculated = "Calories will be recalculated on import."
    func dishFileImportAction(_ count: Int) -> String { count == 1 ? "Import 1 dish" : "Import \(count) dishes" }
    let dishFileCancel = "Cancel"
    func dishFileImported(_ count: Int) -> String { count == 1 ? "1 dish imported" : "\(count) dishes imported" }
    let dishFileErrorNewer = "This file comes from a newer version of the app. Update the app to import it."
    let dishFileErrorInvalid = "This file is not a readable dishes file."
    let dishFileErrorEmpty = "This file contains no dishes."
    let dishFileLabelFallback = "Food not found in the catalog, matched by its name: check it."

    func mealSlotAddTo(_ slot: MealSlot) -> String {
        switch slot {
        case .breakfast: "Add to breakfast"
        case .lunch: "Add to lunch"
        case .snack: "Add as a snack"
        case .dinner: "Add to dinner"
        }
    }
    func mealSlotOptions(_ slot: MealSlot) -> String { "\(mealSlotName(slot)) options" }
    func mealSlotDelete(_ slot: MealSlot) -> String { "Delete \(mealSlotName(slot).lowercased())" }
    func mealSlotDeleteConfirm(_ slot: MealSlot) -> String { "Delete \(mealSlotName(slot).lowercased())?" }
    let slotMenuDeleteBody = "Every food logged at this meal will be removed from the journal."
    let slotMenuDeleteAction = "Delete"
    let slotMenuCancel = "Cancel"
    let journalDayCalendarA11y = "Pick a date"
    func journalDayLoggedA11y(_ date: String) -> String { "\(date), meals logged" }
    func journalDayMacroSummary(protein: String, carbs: String, fat: String) -> String {
        "P\u{00A0}\(protein)\u{00A0}g · C\u{00A0}\(carbs)\u{00A0}g · F\u{00A0}\(fat)\u{00A0}g"
    }
    func journalSlotPickerA11y(_ slot: MealSlot) -> String { "Meal: \(mealSlotName(slot))" }
    let journalSlotPickerHint = "Change meal"
    let todayNotLoggedYet = "Nothing logged yet"
    let slotFoodEditA11y = "Edit"
    let slotFoodDelete = "Delete food"
    func slotFoodDeleted(_ food: String) -> String { "“\(food)” deleted" }
    let slotFoodUndo = "Undo"
    let slotFoodComputing = "calculating…"
    let slotFoodSaved = "saved"
    let slotFoodSameAsYesterday = "I ate the same as yesterday"
    let slotFoodSameAsYesterdayLunch = "Same as yesterday lunch"
    let slotFoodSameAsLastNight = "Same as last night"
    func slotFoodsAdded(_ count: Int) -> String { count == 1 ? "1 food added" : "\(count) foods added" }
    func slotFoodAdded(_ food: String) -> String { "“\(food)” added" }
    let slotFoodToCompute = "to calculate"
    func slotFoodRetry(_ reason: PendingReason, seconds: Int) -> String {
        switch reason {
        case .offline: "Offline · retrying in \(seconds) s"
        case .unreachable: "Server unreachable · retrying in \(seconds) s"
        }
    }
    func slotFoodRetryA11y(_ reason: PendingReason) -> String {
        switch reason {
        case .offline: "Offline, retrying in less than 30 seconds"
        case .unreachable: "Server unreachable, retrying in less than 30 seconds"
        }
    }
    func slotTrayComputing(_ count: Int) -> String { "+ \(count) calculating…" }
    func slotTrayToCompute(_ count: Int) -> String { "+ \(count) to calculate" }

    func todayHeaderRemaining(kcal: String, consumed: String, target: String) -> String {
        "\(kcal)\u{00A0}kcal left · \(consumed) / \(target)"
    }
    func todayHeaderBeyond(kcal: String, consumed: String, target: String) -> String {
        "\(kcal)\u{00A0}kcal over · \(consumed) / \(target)"
    }
    func todayHeaderConsumed(kcal: String) -> String { "\(kcal)\u{00A0}kcal today" }
    let todayMealsHeader = "Today’s meals"
    let todaySummaryHeader = "Day summary"
    let dayCardRingRemaining = "left"
    let dayCardRingBeyond = "over"
    func dayCardRingA11yRemaining(kcal: String, target: String) -> String { "\(kcal) kcal left of \(target)" }
    func dayCardRingA11yBeyond(kcal: String, target: String) -> String { "\(kcal) kcal over the \(target) target" }
    let dayCardConsumed = "Eaten"
    let dayCardConsumedToday = "Eaten today"
    let dayCardOpenDetailA11y = "Open the day detail"
    let nutrientsShownTitle = "Nutrients shown"
    let nutrientsShownSubtitle = "Calories always stay at the top of the card."
    let nutrientsShownReset = "Default"
    func nutrientsShownChosen(_ count: Int) -> String { "On Today · \(count) chosen" }
    let nutrientsShownCapBand = "Beyond six: in the Day detail"
    let nutrientsShownOthers = "Other nutrients"
    let nutrientsShownMoveUp = "Move up"
    let nutrientsShownMoveDown = "Move down"
    func journalFoodDetail(quantity: Int, unit: String, method: String) -> String {
        "\(quantity) \(unit)" + (method.isEmpty || method == "raw" ? "" : " · \(cookingMethod(method).lowercased())")
    }

    let aboutTitle = "About"
    func aboutVersion(_ version: String) -> String { "Version \(version)" }
    let aboutPrivacyTitle = "Privacy"
    let aboutPrivacySummary =
        "Your journal is stored on this device. A cloud vault account is optional (a username, no email): "
        + "it keeps an encrypted copy of your journal and is needed for voice and photo capture. "
        + "No ads, no trackers."
    let aboutPrivacyNetwork =
        "A search sends the text you typed. An analysis sends the foods, quantities and cooking "
        + "methods. No identifier accompanies these requests."
    let aboutPrivacyVault =
        "A voice recording or a meal photo is sent for analysis. A photo is sent without its location "
        + "or other metadata. The recognition server keeps the recording or photo only until it is "
        + "processed, at most 48 hours. This phone keeps a copy until the result arrives, at most "
        + "7 days after sending. The result is delivered to your own vault, encrypted so that only "
        + "your devices can read it. The same goes for the encrypted copy of your journal, which the "
        + "vault server cannot read. Your passphrase never leaves this phone."
    let aboutPrivacyLink = "Read the privacy policy"
    let aboutContactTitle = "Contact us"
    let aboutContactBody = "A question, or something that does not work as it should? Write to us."
    let aboutContactCopied = "No mail app opened: the address is copied."
    let aboutSourcesTitle = "Data sources"
    let aboutSourcesIntro = "The values shown in this app come from open data."
    let aboutSources = [
        "**Ciqual**: [Anses, Ciqual French food composition table](https://ciqual.anses.fr), 2025.",
        "**McCance and Widdowson**: the [Composition of Foods Integrated Dataset](https://www.gov.uk/government/publications/composition-of-foods-integrated-dataset-cofid) (2021) "
            + "contains public sector information licensed under the [Open Government Licence v3.0](https://www.nationalarchives.gov.uk/doc/open-government-licence/version/3/).",
        "**USDA**: U.S. Department of Agriculture, Agricultural Research Service, [FoodData Central](https://fdc.nal.usda.gov), "
            + "and the USDA table of cooking yields. Public domain.",
        "**Open Food Facts**: packaged products, brands and barcodes. Contains information from "
            + "[Open Food Facts](https://world.openfoodfacts.org), which is made available here under the [Open Database License](https://opendatacommons.org/licenses/odbl/1-0/) "
            + "(ODbL). Product photos: Open Food Facts, under the "
            + "[Creative Commons Attribution-ShareAlike 3.0](https://creativecommons.org/licenses/by-sa/3.0/) licence (CC BY-SA).",
        "**EFSA**: dietary reference values behind the daily targets, from the European Food Safety "
            + "Authority (EFSA), [DRV Finder](https://multimedia.efsa.europa.eu/drvs/index.htm).",
    ]
    let aboutSourcesNoEndorsement = "None of these sources endorses Pocket Nutrition."
    let aboutLicenceTitle = "Licence"
    let aboutLicenceBody =
        "This app is free software, released under the [Mozilla Public License 2.0](https://www.mozilla.org/MPL/2.0/). "
        + "You may view, modify and redistribute its source code."
    let aboutLicenceServers =
        "The servers it talks to are free software too, under the "
        + "[GNU Affero General Public License v3 or later](https://www.gnu.org/licenses/agpl-3.0.html): their source code is at "
        + "[github.com/pocket-nutrition](https://github.com/pocket-nutrition), and you can run your own."
    let aboutSourceLink = "View the source code"
    let aboutThirdPartyTitle = "Third-party components"
    let aboutThirdPartyIntro = "This app includes the components below. Their notices are reproduced as their licences ask."
    let aboutWordlistCredit =
        "**EFF Long Wordlist**: © Electronic Frontier Foundation, [eff.org/dice](https://www.eff.org/dice), under the "
        + "[Creative Commons Attribution 3.0 United States](https://creativecommons.org/licenses/by/3.0/us/) licence. It suggests passphrases; "
        + "the dice numbers are left out."
    let aboutClose = "Close"

    let settingsTitle = "Settings"

    let aboutLanguageTitle = "Language"
    let aboutLanguageAuto = "Automatic"
    let aboutLanguageFr = "Français"
    let aboutLanguageEn = "English"

    let searchPlaceholder = "Search for a food…"
    let searchNoResults = "No results"
    let searchProductBadge = "Product"
    let searchRecipePrefix = "Recipe: %@"
    let searchRecipeComponentCount = "%d ingredients"
    let searchSectionRecipes = "Recipes"
    let searchSectionIngredients = "Ingredients"
    let searchSectionProducts = "Branded products"
    let searchCancel = "Cancel"

    func mealSlotName(_ slot: MealSlot) -> String {
        switch slot {
        case .breakfast: "Breakfast"
        case .lunch: "Lunch"
        case .dinner: "Dinner"
        case .snack: "Snack"
        }
    }
    func recentsTitle(_ slot: MealSlot) -> String {
        switch slot {
        case .breakfast: "Often at breakfast"
        case .lunch: "Often at lunch"
        case .dinner: "Often at dinner"
        case .snack: "Often as a snack"
        }
    }
    func recentDetail(quantity: Double, portionUnit: String?, method: String) -> String { recentQuantityText(quantity, portionUnit: portionUnit) + (method.isEmpty || method == "raw" ? "" : " · \(cookingMethod(method).lowercased())") }
    let saveAsDish = "Save as dish"
    let dishNameField = "Dish name"
    func dishServings(_ count: Int) -> String { "Makes \(count) portion\(count == 1 ? "" : "s")" }
    let dishSave = "Save"
    func dishUpdate(_ name: String) -> String { "Update “\(name)”" }
    let mealMenuA11y = "Meal options"
    func dishPartsUnit(servings: Int, parts: Double) -> String { servings > 1 ? "of \(servings) portions" : "×" }
    let deleteDish = "Delete dish"
    func quickAddRow(_ kcal: Int) -> String { "Add \(kcal) kcal" }
    let quickAddNote = "Entered manually"
    let mealEmpty = "Search for a food above to get started"
    let mealAnalysing = "Analyzing…"
    func mealAnalyse(count: Int) -> String {
        "Analyze the meal (\(count) item\(count != 1 ? "s" : ""))"
    }
    let mealRemove = "Remove"
    let collapse = "Collapse"
    let portionDecrease = "Decrease the quantity"
    let portionIncrease = "Increase the quantity"
    let rowConfirm = "OK"
    let rowConfirmA11y = "OK, close the food"
    let rowExpanded = "Expanded"
    let rowCollapsed = "Collapsed"
    let mealQuantity = "Quantity"
    let mealCooking = "Cooking"

    let addTileBarcode = "Barcode"
    let addTilePhoto = "Photo"
    let addTileDictate = "Dictate"
    let addVaultLine = "Photo and dictation go through your vault."
    let addVaultActivate = "Turn on"
    let addLockedA11y = "Needs the vault"
    let addTabRecents = "Recent"
    let addTabFavourites = "Favorites"
    let addTabDishes = "My dishes"
    let addPillAll = "All"
    let addPillDishes = "My dishes"
    let addPillFoods = "Foods"
    let addPillProducts = "Store-bought"
    func addSeeAllProducts(_ count: Int) -> String { "See all \(count) products" }
    func addPillA11y(_ filter: String, count: Int) -> String { "\(filter), \(count) result\(count == 1 ? "" : "s")" }
    let addSectionOnPhone = "On this phone"
    let addSectionCatalogue = "Catalog"
    let addYourPortion = "your portion"
    func addA11y(_ name: String) -> String { "Add \(name)" }
    func addedA11y(_ name: String) -> String { "\(name) added" }
    let addFavouriteAdd = "Add to favorites"
    let addFavouriteRemove = "Remove from favorites"
    let addFavouritesEmpty = "Tap ★ on a food to find it here."
    let addMenuQuickAdd = "Quick add"
    let addClearSearchA11y = "Clear the search"
    let addQuickAddField = "Energy (kcal)"
    func addTraySummary(_ slot: MealSlot, count: Int) -> String { "\(mealSlotName(slot)) · \(addTrayFoods(count))" }
    func addTrayFoods(_ count: Int) -> String { "\(count) food\(count == 1 ? "" : "s")" }
    let addTrayExpandA11y = "Show the meal"
    let addTrayCollapse = "Collapse"
    let addMealTotal = "Meal total"
    let addClose = "Close"
    let addDone = "Done"
    let addLastAdded = "Last added"
    let dishDiscardTitle = "Discard this dish?"
    let dishDiscardBody = "The foods you added will not be saved."
    let dishDiscardConfirm = "Discard"
    let dishDiscardKeep = "Keep editing"
    func recentsYesterday(_ slot: MealSlot) -> String {
        switch slot {
        case .breakfast: "Yesterday at breakfast"
        case .lunch: "Yesterday at lunch"
        case .dinner: "Yesterday at dinner"
        case .snack: "Yesterday as a snack"
        }
    }
    func trayTitle(_ slot: MealSlot) -> String {
        switch slot {
        case .breakfast: "My breakfast"
        case .lunch: "My lunch"
        case .dinner: "My dinner"
        case .snack: "My snack"
        }
    }

    func cookingMethod(_ id: String) -> String {
        switch id {
        case "raw": return "Raw"
        case "boiled": return "Boiled"
        case "steamed": return "Steamed"
        case "grilled": return "Grilled"
        case "roasted": return "Roasted"
        case "fried": return "Fried"
        default: return "cooked (generic)"
        }
    }

    let nutrientEnergy = "Energy"
    let nutrientProtein = "Protein"
    let nutrientCarbs = "Carbs"
    let nutrientFat = "Fat"
    let nutrientProteinAbbr = "P"
    let nutrientCarbsAbbr = "C"
    let nutrientFatAbbr = "F"

    let resultsTotal = "Meal total"
    let resultsEdit = "Edit the meal"
    let resultsUnavailable = "Data unavailable for this food."
    let resultsTotalUnknown = "— kcal"
    func resultsRowSummary(quantity: Double, unit: String, method: String, state: String) -> String {
        "\(formatNumber(quantity, lang: "en")) \(unit) · \(method) · weighed \(state)"
    }

    func measuredState(_ id: String) -> String {
        switch id {
        case "raw": return "raw"
        case "cooked": return "cooked"
        default: return id
        }
    }
    let measuredBeforeLong = "Before cooking"
    let measuredAfterLong = "After cooking"
    let weighedLabel = "Weighed:"
    let weighedGroupAria = "Weighed before or after cooking"
    func weighedInline(_ when: String) -> String { "(weighed \(when) cooking)" }
    func measuredWhen(_ state: String) -> String { state == "cooked" ? "after" : "before" }
    let changeCooking = "Change cooking method and weighed state"
    let ingredientReport = "Report"
    let ingredientReportAria = "Report an inaccuracy"

    let feedbackTitle = "Report an inaccuracy"
    let feedbackIntro = "Choose a category, then the specific error."
    let feedbackReferenceWeight = "Reference weight"
    let feedbackDisplayUnit = "Display unit"
    let feedbackUnits = "Units"
    let feedbackComment = "Comment (optional)"
    let feedbackAdd = "Add"
    let feedbackRemoveCorrection = "Remove this correction"
    let feedbackSubmit = "Submit the report"
    let feedbackSubmitting = "Sending…"
    let feedbackSuccess = "Thanks, your report has been sent to the team."
    let feedbackFailure = "Could not send right now. Try again later."
    let feedbackClose = "Close"
    let feedbackUnitAria = "unit"

    // Feedback form: current data and per-field help (client-authored)
    let feedbackPendingTitle = "Corrections to send"
    let feedbackCurrentDataTitle = "Current data"
    let feedbackCurrentDataLoading = "Loading the full data…"
    let feedbackCorrectValue = "Correct value"
    func feedbackCurrent(_ value: String) -> String { "current: \(value)" }
    func feedbackHelp(_ code: String) -> String? {
        switch code {
        case "energy", "protein", "fat", "carbs", "fiber": "Value per 100 g of the raw food."
        case "other_nutrient": "Name the nutrient and its value per 100 g."
        case "name_fr", "name_en": "The name this food should be shown and found under."
        case "food_group": "The family this food belongs to."
        case "aliases": "Other names people search this food by."
        case "wrong_ingredient": "The search matched another food than the one you meant."
        case "reference_weight": "Weight of one typical portion or piece."
        case "serving_unit": "A unit you would like to count this food in."
        case "display_unit": "The unit quantities are shown in."
        case "serving_mode": "Whether this food is counted by piece, by weight or by volume."
        case "density": "Grams per millilitre, to convert a volume to a weight."
        case "yield": "Cooked weight as a percentage of the raw weight: 100 g raw that weighs 75 g cooked is 75 %."
        case "cooking_method": "A way of cooking this food that the app does not offer."
        case "raw_cooked": "How this food is eaten: raw, cooked, or both. Choose the right answer if the current one is wrong."
        case "free": "Anything else, or information we do not have yet."
        default: nil
        }
    }
    let feedbackTechIngredient = "Ingredient"
    let feedbackTechCooking = "Cooking chosen"
    let feedbackTechMeasured = "Weight entered"
    let feedbackTechEatability = "Eaten"
    let feedbackTechYields = "Yield after cooking"
    let feedbackTechYieldNone = "none recorded (weight unchanged)"
    let feedbackTechReferenceWeight = "Reference weight"
    let feedbackTechUnits = "Units"
    let feedbackTechFoodGroup = "Food group"
    let feedbackTechPer100 = "Per 100 g (raw)"
    func feedbackEatability(raw: Bool?, cooked: Bool?) -> String? {
        switch (raw, cooked) {
        case (true, true): "raw or cooked"
        case (true, _): "raw"
        case (false, _), (_, true): "cooked only"
        default: nil
        }
    }
    func feedbackMeasuredState(_ state: String) -> String { state == "cooked" ? "cooked weight" : "raw weight" }

    let scanBarcodeButton = "Scan a barcode"
    let scanExplainerTitle = "Scan a product"
    let scanExplainerBody =
        "Pocket Nutrition needs camera access to scan a product's barcode and look up its "
        + "nutritional values. No photo is saved."
    let scanExplainerContinue = "Continue"
    let scanExplainerNotNow = "Not now"
    let scanSettingsTitle = "Allow camera access"
    let scanSettingsBody =
        "Camera access was denied. Open Settings to allow it."
    let scanSettingsOpenSettings = "Open Settings"
    let scanLookingUp = "Looking up product…"
    let scanNotFoundTitle = "Product not found"
    let scanNotFound = "This barcode is not in our database yet. Search for its ingredients by name; you can then save the meal as a dish to reuse it."
    let scanReport = "Report this product"
    let scanReportSent = "Thanks, reported"
    let scanErrorTitle = "Scan failed"
    let scanUnavailableTitle = "Scan unavailable"
    let scanUnavailable = "Barcode scanning is not available on this device."

    func yieldHint(display: String, heavier: Bool) -> String {
        "This food weighs \(display)x \(heavier ? "heavier" : "lighter") once cooked"
    }

    func error(_ message: String) -> String { "Error: \(message)" }
    func apiError(_ failure: ApiError) -> String {
        switch failure {
        case .offline: "no internet connection"
        case .timedOut: "the server is not responding"
        case .unreachable: "the server cannot be reached"
        case .badStatus(let code): "the server returned status \(code)"
        case .malformedResponse: "unreadable response from the server"
        }
    }
    let retry = "Retry"

    // MARK: - Photo and voice capture (the recognition endpoint is not in contracts 2.0.0)

    let recognitionSaved = "Saved."
    let recognitionClearFailed = "Could not remove the key from the device Keychain."

    // Servers (Settings › Serveurs): the deck's servers group (contracts 2.26.0); RecognitionNoticeTests keeps
    // them equal.
    let serversTitle = "Servers"
    let serversSummaryOfficial = "You’re using Pocket Nutrition’s official servers."
    let serversSummaryCustom = "You’re using at least one custom server."
    let serversSummaryWhat = "They power food search, photo and voice recognition, and the encrypted backup of your journal."
    let serversNutritionTitle = "Nutrition data"
    let serversNutritionSubtitle = "Food search and nutritional values"
    let serversNutritionBody = "Used to search for foods, read barcodes and work out the nutritional values of your meals. This server never receives your photos or your voice."
    let serversRecognitionTitle = "Photo and voice recognition"
    let serversRecognitionSubtitle = "Analyzes the foods in your photos or in an audio recording"
    let serversVaultSubtitle = "Encrypted copy of your journal, across your devices"
    let serversStatusOfficial = "Official"
    let serversStatusCustom = "Custom"
    let serversStatusVaultOff = "Off"
    let serversStatusVaultOn = "On"
    let serversStatusVaultLocked = "Locked"
    let serversActivateVault = "Turn on the vault"
    let serversHowTitle = "How it works"
    let serversHowStep1 = "Your meal photos and audio recordings are sent to the recognition server, which analyzes the foods in them."
    let serversHowStep2 = "They stay on the phone until the result has been received (7 days at most), then they are deleted."
    let serversHowStep3 = "The result is placed in your vault, encrypted so that only your devices can read it."
    let serversCardFromTemplate = "Provided by {server}"
    let serversOtherServer = "Use another server"
    let serversOtherServerHint = "Address and API key of another server"
    let serversOtherServerHintNutrition = "Address of another server"
    let serversOwnServerTrustHint = "Only use a server you trust: your photos and recordings are sent to it."
    let serversAddressLabel = "Server address"
    let serversApiKeyLabel = "API key, if needed"
    let serversKeyKeepHint = "Key saved — leave empty to keep it"
    let serversSave = "Save"
    let serversUseAddress = "Use this address"
    let serversBackToOfficial = "Back to official server"
    let serversAddressInvalid = "Invalid address. Use a full https:// URL, for example https://example.org"
    let serversAddressInvalidNutrition = "Invalid address. Use a full URL, for example https://example.org"
    let serversKeySaveFailed = "Could not store the key in the device Keychain."

    let recognitionNoticeTitle = "Photo and voice recognition"
    let recognitionClosedBody = "Photo and voice recognition is not open yet. "
        + "You can use your own server in Settings\u{00A0}› Servers\u{00A0}› Photo and voice recognition."

    // Server messages and server card: the deck's serverNotice, openLink and recognitionServer (contracts
    // 2.25.0); RecognitionNoticeTests keeps them equal.
    let serverNoticeFromTemplate = "Message from {server}"
    let serverNoticeReadMore = "Read more"
    let serverNoticeShowLess = "Show less"
    let serverNoticeDismiss = "Got it"
    let serverNoticeLearnMore = "Learn more"
    let openLinkTitle = "Open a web page?"
    let openLinkBodyTemplate = "This link comes from the server {server} and opens in your browser:"
    let openLinkCancel = "Cancel"
    let openLinkOpen = "Open"
    let recognitionServerAboutTitle = "About this server"
    let recognitionServerPrivacyPolicy = "Privacy policy"
    let recognitionServerVersionTemplate = "Version {version}"

    // MARK: - Cloud vault (client-authored, except vaultTitle: the deck's vault.title since contracts 2.26.0)

    let vaultTitle = "Cloud vault"
    let vaultIntro = "Keep an encrypted copy of your journal and targets, and use them on your other devices. Optional, no email."
    let vaultOpen = "Open"
    let vaultServerLabel = "Server address"
    let vaultCheckServer = "Check server"
    let vaultRegistrationClosed = "This server is not accepting new accounts. You can only log in to it."
    let vaultUsernameLabel = "Username"
    let vaultPassphraseLabel = "Passphrase"
    let vaultPassphraseConfirmLabel = "Confirm passphrase"
    let vaultPassphraseHint = "At least 12 characters. It never leaves your phone and nobody can recover it for you."
    let vaultCreateAccount = "Create account"
    let vaultLogin = "Log in"
    let vaultRecoveryTitle = "Your emergency kit"
    let vaultRecoveryBody = "You need your passphrase to log in to your vault on a new phone. If you forget it, only a device that is still logged in can set a new one: we cannot recover it for you. Send this kit to yourself or save it in your password manager, not only on this phone."
    let vaultRecoveryCopy = "Copy kit"
    let vaultRecoveryCopied = "Kit copied"
    let vaultRecoveryContinue = "Finish creating the account"
    let vaultLogout = "Log out of this device"
    let vaultLogoutUnreached = "This device is logged out, but the server could not be told. Revoke it from another logged-in device."
    let vaultDeleteAccount = "Delete my account and data"
    let vaultDeleteBody = "Permanently erases the account and everything stored on the server. Enter your passphrase to confirm."
    let vaultDeleteConfirm = "Delete permanently"
    let vaultCancel = "Cancel"
    let vaultErrInvalidServer = "Invalid address. Use a full https:// URL, for example https://example.org"
    let vaultErrNotAVault = "This address does not answer like a vault server."
    let vaultErrOffline = "Could not reach the server. Check your connection and try again."
    let vaultErrInvalidUsername = "Invalid username: 3 to 64 characters from a-z, 0-9, \"_\", \".\" and \"-\"."
    let vaultErrPassphraseShort = "The passphrase must be at least 12 characters."
    let vaultErrPassphraseMismatch = "The two passphrases do not match."
    let vaultErrUsernameTaken = "That username is already taken."
    let vaultErrRegistrationClosed = "This server is not accepting new accounts."
    let vaultErrInvalidCredentials = "Wrong username or passphrase."
    let vaultErrUnsafeKdf = "The server asked for security settings that are too weak. Login refused as a precaution."
    let vaultErrKeyring = "The server answered, but your keys could not be opened by this version of the app."
    let vaultErrServer = "The server had a problem. Try again later."
    let vaultErrKeychain = "Could not save the session in the device Keychain."
    let vaultErrCrypto = "Key derivation failed on this device."
    func vaultServerFound(_ name: String) -> String { "Server found: \(name)" }
    func vaultSignedInAs(_ username: String, host: String) -> String { "Logged in as \(username) on \(host)" }
    func vaultErrTooManyAttempts(_ seconds: Int?) -> String { seconds.map { "Too many attempts. Try again in \(max(1, ($0 + 59) / 60)) min." } ?? "Too many attempts. Try again later." }
    let vaultHeroTitle = "Your private vault"
    let vaultBenefitSync = "Your whole journal is saved there and stays in step on all your devices."
    func vaultTransferHint(_ meals: Int) -> String {
        meals == 1 ? "Your meal will be saved to the vault right away." : "Your \(meals) meals will be saved to the vault right away."
    }
    let vaultSyncing = "Syncing your journal…"
    func vaultSynced(_ meals: Int) -> String { meals == 1 ? "Journal synced: 1 meal" : "Journal synced: \(meals) meals" }
    let vaultSyncOffline = "Offline. Your meals will sync as soon as the vault can be reached."
    let vaultSyncFull = "Your vault is full. Free some space to keep syncing."
    let vaultSyncFailed = "The sync ran into a problem. It will try again."
    let vaultSyncNow = "Sync now"
    let vaultBenefitVoice = "Dictate your meals out loud instead of typing them."
    let vaultBenefitPrivate = "Your data is encrypted before it leaves your phone and stays encrypted in the cloud. Nobody else can read it, not even us."
    func vaultOfficialServer(_ host: String) -> String { "Official vault: \(host)" }
    let vaultAdvanced = "Advanced"
    let vaultAdvancedHint = "Most people never need this. Use your own vault server instead of the official one."
    let vaultCreateVault = "Create my vault"
    let vaultGeneratedHint = "We generate a strong passphrase for you. You will keep it in an emergency kit on the next screen."
    let vaultOwnPassphrase = "Choose my own passphrase"
    let vaultGeneratePassphrase = "Generate one for me instead"
    let vaultRecoveryKeyLabel = "Recovery key"
    let vaultKitShare = "Send or save…"
    func vaultKitText(host: String, username: String, passphrase: String?, recoveryKey: String) -> String {
        var lines = ["Pocket Nutrition vault: emergency kit", "Server: \(host)", "Username: \(username)"]
        if let passphrase { lines.append("Passphrase: \(passphrase)") }
        lines.append("Recovery key: \(recoveryKey)")
        lines.append("")
        lines.append("Keep this somewhere safe and private. Nobody, including us, can recover it for you.")
        return lines.joined(separator: "\n")
    }
    let vaultConnecting = "Connecting to the vault…"
    let vaultRetry = "Try again"
    let journalVaultCardTitle = "Activate your vault"
    let journalVaultCardBody = "Save your journal in an encrypted vault that only you can open, and dictate your meals."
    let journalVaultCardAction = "Activate"
    let journalVaultCardLater = "Not now"
    func vaultViewerOnComputer(_ address: String) -> String { "On a computer, read your journal at \(address)" }
    let vaultViewerSend = "Send the link"
    let vaultViewerShareMessage = "My Pocket Nutrition journal, to open on a computer:"

    // Vault account security
    let vaultLockReason = "Unlock your vault settings"
    let vaultLockEnableReason = "Confirm it is you to turn on the vault lock"
    let vaultLockPasscode = "the device passcode"
    let vaultLockedTitle = "Vault locked"
    let vaultLockedBody = "Your journal keeps syncing. Unlock to manage your account."
    let vaultUnlock = "Unlock"
    let vaultSessionTitle = "Session expiration"
    func vaultLockToggle(_ biometry: String) -> String { "Lock with \(biometry)" }
    let vaultTimeoutLabel = "Expire after"
    func vaultTimeoutOption(_ timeout: VaultSessionTimeout) -> String {
        switch timeout {
        case .immediately: "Immediately"
        case .oneMinute: "1 minute"
        case .fiveMinutes: "5 minutes"
        case .fifteenMinutes: "15 minutes"
        case .thirtyMinutes: "30 minutes"
        case .oneHour: "1 hour"
        case .fourHours: "4 hours"
        case .onRestart: "When the app restarts"
        case .never: "Never"
        }
    }
    let vaultTimeoutActionLabel = "When it expires"
    func vaultTimeoutAction(_ action: VaultTimeoutAction) -> String {
        switch action {
        case .lock: "Lock"
        case .logOut: "Log out"
        }
    }
    let vaultSessionHint = "Time spent with the app in the background. Logging out keeps your meals on this phone; you log in again with your passphrase. Turn on the lock to be able to lock instead."
    let vaultSessionHintLock = "Time spent with the app in the background. Locking only hides these settings: your journal keeps syncing."
    let vaultDevicesTitle = "Manage devices"
    let vaultDevices = "Devices"
    let vaultDevicesHint = "Every device logged in to your vault. Revoke one you lost or no longer use: it stops syncing at once."
    let vaultDevicesEmpty = "No device found."
    let vaultDeviceUnnamed = "Unnamed device"
    func vaultDeviceLinked(_ date: String) -> String { "Logged in \(date)" }
    let vaultThisDevice = "This device"
    let vaultRevoke = "Revoke"
    func vaultRevokeTitle(_ label: String) -> String { "Revoke \(label)?" }
    let vaultRevokeBody = "That device is logged out of the vault. What it already downloaded stays on it."
    let vaultOtherOptions = "Other options"
    let vaultFingerprintTitle = "Fingerprint phrase"
    let vaultFingerprintExplanation = "This phrase names your account's keys. It is the same on all your devices; if another device shows different words, it was not given your real keys."
    let vaultChangePassphraseTitle = "Change passphrase"
    let vaultNewPassphrase = "New passphrase"
    let vaultTwoFactorTitle = "Two-factor authentication"
    let vaultTwoFactorOff = "Two-factor is off"
    let vaultTwoFactorIntro = "Logging in on a new device will also ask for a code from an authenticator app (Passwords, 1Password, Google Authenticator…). Devices already logged in are not affected. Enter your passphrase to start."
    let vaultTwoFactorStart = "Set up two-factor"
    let vaultTwoFactorSetupTitle = "Add the vault to your authenticator"
    let vaultTwoFactorSetupBody = "Add this account to your authenticator app, then type the 6-digit code it shows."
    let vaultTwoFactorOpenApp = "Open in my authenticator app"
    let vaultTwoFactorQR = "QR code to scan with an authenticator on another device"
    let vaultTwoFactorManual = "Or type this key into the app:"
    let vaultTwoFactorCodeLabel = "6-digit code"
    let vaultTwoFactorConfirm = "Turn on two-factor"
    let vaultTwoFactorOn = "Two-factor is on"
    func vaultTwoFactorOnBody(_ recoveryCodesLeft: Int) -> String { "A code is asked for when logging in on a new device. \(recoveryCodesLeft) recovery code\(recoveryCodesLeft == 1 ? "" : "s") left. To turn it off, enter your passphrase and a code." }
    let vaultTwoFactorCodeOrRecovery = "Code or recovery code"
    let vaultTwoFactorDisable = "Turn off two-factor"
    let vaultTwoFactorLoginHint = "This account uses two-factor. Enter the code from your authenticator app, or a recovery code."
    let vaultRecoveryCodesTitle = "Your recovery codes"
    let vaultRecoveryCodesBody = "Each code logs you in once if you lose your authenticator. They are shown only now: save them with your emergency kit."
    let vaultRecoveryCodesDone = "I have saved them"
    func vaultRecoveryCodesText(_ codes: [String]) -> String {
        (["Pocket Nutrition vault: two-factor recovery codes"] + codes + ["", "Each code works once."]).joined(separator: "\n")
    }
    let vaultCopy = "Copy"
    let vaultCopied = "Copied"
    let vaultErrInvalidTwoFactor = "Wrong or already used code."
    let vaultErrKeyringConflict = "Your keys were changed from another device. Reopen this screen and try again."
    let vaultErrNoPassphrase = "This account has no passphrase to change."
    let vaultErrTwoFactorChanged = "Two-factor was changed from another device. Reopen this screen."
    let vaultErrDeviceRevoked = "This device is no longer logged in to the vault. Log out and log in again."
    let vaultErrTwoFactorRequired = "Two-factor login is on: enter a code from your authenticator app or a recovery code."

    let vaultFingerprintNotPassphrase = "This is not your passphrase: it only checks that another device has the same keys."

    let vaultKitShared = "Kit saved"
    let vaultKitCannotShowAgain = "The passphrase cannot be shown again; without it a new device cannot be linked. The recovery key does not replace it."
    let vaultKitSaveFirst = "First copy the kit, or send or save it somewhere safe."
    func vaultKitWordPrompt(_ position: Int) -> String { "Type word \(position) of your passphrase" }
    let vaultKitWholePrompt = "Type your passphrase"
    let vaultKitWordWrong = "That does not match. Check your saved kit."

    let vaultPassphraseChoiceGenerated = "Generate a passphrase (recommended)"
    let vaultPassphraseChoiceOwn = "Choose my own"
    let vaultResetIntro = "You do not need your current passphrase: this phone is linked and holds your keys, so it can set a new one even if you forgot it. Here is what will happen:"
    let vaultResetEffects = [
        "A new emergency kit is created and shown once, with your new passphrase.",
        "Your other linked devices and the web viewer are logged out. They must log in again with the new passphrase.",
        "Your old kit stops working.",
        "This phone stays linked and your journal is kept as it is.",
    ]
    let vaultResetTwoFactorHint = "Two-factor login is on: enter a code from your authenticator app or a recovery code."
    let vaultResetConfirm = "Change passphrase"
    let vaultResetReason = "Confirm it is you to change your vault passphrase"
    let vaultResetNeedsPasscode = "Set a passcode on this device first: it is what protects this step."
    let vaultResetAuthFailed = "The device could not confirm it is you. Nothing was changed."
    let vaultResetDoneTitle = "Your new emergency kit"
    func vaultResetDoneBody(_ revokedDevices: Int) -> String {
        let devices = revokedDevices == 0 ? "No other device was logged in." : "\(revokedDevices) other device\(revokedDevices == 1 ? " was" : "s were") logged out."
        return "Your passphrase was replaced. \(devices) Save this kit before you leave this screen."
    }
    let vaultResetFinish = "Done, my kit is saved"

    let voiceRetryLookup = "Retry lookup"
    let voiceStorageUnavailable = "Storage unavailable — your recordings are kept on the phone. Try again."
    let voiceMicExplainerTitle = "Microphone access"
    let voiceMicExplainerBody = "Pocket Nutrition records a few seconds of your voice to describe a meal. The recording is sent to your recognition server and stays on the phone until the result has been received (7 days at most), then it is deleted."
    let voiceMicExplainerContinue = "Continue"
    let voiceMicDeniedTitle = "Microphone is off"
    let voiceMicDeniedBody = "Microphone access is denied. Allow it in the iPhone Settings to record a meal."
    let voiceMicFailed = "Could not start recording."
    let voiceSaveFailed = "Could not save the recording on the phone."
    let voiceStatusPendingUpload = "Waiting to send"
    let voiceStatusQueued = "Will be processed soon"
    let voiceStatusTranscribing = "Transcribing…"
    let voiceStatusExtracting = "Finding foods…"
    let voiceStatusFailed = "Failed"
    let voiceStatusInProgress = "In progress…"
    let voicePendingOffline = "Waiting to send — offline"
    let voiceSendNow = "Send now"
    let voiceRetry = "Send again"
    let voiceOpen = "Open"
    let voiceRefresh = "Refresh"
    let voiceDismiss = "Dismiss"
    func journalCaptureTitle(isPhoto: Bool, stage: CaptureRowStage, time: String) -> String {
        let kind = isPhoto ? "Photo" : "Dictation"
        switch stage {
        case .analysing: return "\(kind) being analysed\u{00A0}·\u{00A0}\(time)"
        case .analysed: return "\(kind) analysed\u{00A0}·\u{00A0}\(time)"
        case .failed: return "\(kind) not analysed\u{00A0}·\u{00A0}\(time)"
        }
    }
    let voiceDeleteTitle = "Delete this capture?"
    func voiceDeleteBody(hasAudio: Bool, ready: Bool) -> String {
        if ready { return "The result will be removed from this phone. This cannot be undone." }
        if hasAudio { return "The recording may not have been analysed yet: it will be removed from this phone. This cannot be undone." }
        return "This cannot be undone."
    }
    let voiceDeleteConfirm = "Delete"
    let photoStart = "Photograph a meal"
    let captureVaultTitle = "Vault needed"
    let captureVaultBody = "Dictated and photographed meals come back to you through your encrypted vault: activate it to use them."
    let photoExplainerTitle = "Meal photo"
    let photoExplainerBody = "Pocket Nutrition sends the photo of your meal to your recognition server, which finds the foods in it. The photo is sent without its location or other metadata, and stays on the phone until the result has been received (7 days at most), then it is deleted."
    let photoTake = "Take a photo"
    let photoChoose = "Choose from library"
    let photoSaveFailed = "The photo could not be saved."
    let photoCameraDeniedTitle = "Camera access is off"
    let photoCameraDeniedBody = "Allow camera access for Pocket Nutrition in Settings to photograph a meal. You can still choose a photo from your library."
    let photoDescriptionTitle = "What was seen"
    let dictationAnalyzing = "Analysing your meal…"
    let dictationAnalyzingDetail = "This may take a while. You can keep going or leave: the result will wait for you in your journal."
    let dictationSavedOffline = "Saved. It will be sent as soon as you are back online."
    let dictationFailed = "Your meal could not be analysed."
    let dictationNothing = "Nothing could be added."
    let dictationReview = "Review"
    func dictationSkipped(added: Int, names: String) -> String { "Added \(added). Could not add: \(names)." }
    func dictationPanelTitle(_ slot: MealSlot) -> String { "Dictation · \(mealSlotName(slot))" }
    let dictationHint = "Say the foods, the amounts and how they were cooked."
    let dictationHintLimit = "At 60 s, the recording stops and is sent."
    func dictationSeconds(_ seconds: Int) -> String { "\(seconds) s" }
    func dictationOfLimit(_ limit: Int) -> String { "of \(limit) s" }
    func dictationRemaining(_ seconds: Int) -> String { "\(seconds) s left" }
    func dictationTimeA11y(_ seconds: Int, of limit: Int) -> String {
        "\(seconds) second\(seconds == 1 ? "" : "s") of \(limit)"
    }
    func dictationRemainingA11y(_ seconds: Int) -> String { "\(seconds) seconds left" }
    let dictationSend = "Stop and send"
    let dictationErase = "Erase"
    let dictationEraseA11y = "Erase the dictation"
    let dictationEraseConfirmTitle = "Erase the dictation?"
    let dictationEraseConfirmBody = "What you have said so far will not be sent."
    let dictationEraseKeep = "Keep recording"
    let dictationSent = "Dictation sent"
    let dictationErased = "Dictation erased"
    let voiceApiKeyRefused = "API key refused"
    let voiceExpiredKept = "Expired — the recording is still on your phone"
    let voiceGoneKept = "Result not found on the server — the recording is still on your phone"
    let voiceFailedKept = "Processing failed — the recording is still on your phone"
    let voiceUnrecoverable = "The recording is no longer available, so it cannot be sent again."
    let voiceReviewTitle = "Review"
    let voiceTranscriptTitle = "What was heard"
    let voiceSkipItem = "Skip this item"
    let voiceNoCandidates = "No food suggested"
    let voiceAddToMeal = "Add to meal"
    let voiceImporting = "Looking up foods…"
    let voiceSkippedTitle = "Skipped items"
    let voiceNothingImported = "Nothing could be added."
    let voiceContinue = "Continue"
    let voiceReasonNoCandidate = "no food suggested"
    let voiceReasonUnknown = "food not found in the catalogue"
    let voiceReasonNotBuildable = "not enough data (weight or cooking method unknown)"
    let voiceReasonLookupFailed = "lookup failed (network)"
    func voiceReadyItems(_ count: Int) -> String { "Ready — \(count) item\(count == 1 ? "" : "s")" }
    func voiceSkippedItem(_ text: String, reason: String) -> String { "“\(text)”: \(reason)" }
}

// MARK: - Daily targets (client-authored, see `TargetsStrings`)

extension EnStrings {
    var targetsPreviewToggle: String { "Daily targets (preview)" }
    var targetsPreviewBody: String {
        "Daily targets calculated from EFSA's reference values, on this phone. "
            + "Your profile, targets and weight are stored on this phone. With a vault account, "
            + "an encrypted copy is kept there too, which the server cannot read."
    }
    var targetsTitle: String { "Daily targets" }
    var targetsSetMine: String { "Set my targets" }
    var targetsEditAnswers: String { "Edit my answers" }
    var targetsScreenTitle: String { "My targets" }
    var targetsExplanationTitle: String { "How is this calculated" }
    var targetsNeedConnection: String { "Targets need a connection the first time." }
    var targetsNotMedicalAdvice: String { "Information, not medical advice." }
    func targetsUnsupported(_ reason: UnsupportedTargetReason) -> String {
        switch reason {
        case .infant: "A child under one year old needs a health professional's advice."
        case .pregnancyUnder18, .lactationUnder18:
            "EFSA's values for pregnancy and breastfeeding are for adults. "
                + "Ask a health professional for your targets; you can enter them yourself."
        }
    }
    var targetsNoProfile: String { "No profile: every target comes from a value you entered." }

    var qSkip: String { "Skip, I'll enter my own values" }
    var qNext: String { "Next" }
    var qBack: String { "Back" }
    var qSave: String { "Save" }
    func qStep(_ index: Int, of total: Int) -> String { "Step \(index) of \(total)" }
    var qBirthYear: String { "Birth year" }
    var qBody: String { "Weight and height" }
    var qHeight: String { "Height (cm)" }
    var qWeight: String { "Weight (kg)" }
    var qHeightNote: String { "Height is kept for later: EFSA's values use only weight." }
    var qBasis: String { "Calculation basis" }
    var qBasisNote: String {
        "EFSA publishes different values for women and men. We never ask for your gender: "
            + "choose the values to calculate with."
    }
    func basisName(_ basis: CalculationBasis) -> String {
        switch basis {
        case .female: "Female reference values"
        case .male: "Male reference values"
        case .average: "An average of both"
        }
    }
    var qPostmenopausal: String { "Postmenopausal?" }
    var qYes: String { "Yes" }
    var qNo: String { "No" }
    var qSituation: String { "Situation" }
    var qSituationFemaleOnly: String { "Offered with the female reference values." }
    func situationName(_ situation: TargetSituation) -> String {
        switch situation {
        case .none: "None of these"
        case .pregnant: "Pregnant"
        case .lactating: "Breastfeeding"
        }
    }
    var qTrimester: String { "Trimester" }
    func trimesterName(_ trimester: Int) -> String {
        switch trimester {
        case 1: "1st trimester"
        case 2: "2nd trimester"
        default: "3rd trimester"
        }
    }
    var qLactation: String { "Since the birth" }
    func lactationName(_ period: LactationPeriod) -> String {
        switch period {
        case .firstSixMonths: "0 to 6 months"
        case .afterSixMonths: "More than 6 months"
        }
    }
    var qActivity: String { "Activity level" }
    func activityName(_ level: ActivityLevel) -> String {
        switch level {
        case .sedentary: "Sedentary"
        case .moderate: "Moderately active"
        case .active: "Active"
        case .veryActive: "Very active"
        }
    }
    func activityExample(_ level: ActivityLevel) -> String {
        switch level {
        case .sedentary: "Desk job, little walking"
        case .moderate: "On your feet part of the day, or 3 sessions a week"
        case .active: "Physical job, or daily exercise"
        case .veryActive: "Hard physical job or intense daily training"
        }
    }
    var qPreview: String { "Your targets" }
    var qPreviewBody: String { "From EFSA's reference values. You can change any of them later." }

    var presetTitle: String { "Preset" }
    func presetName(_ preset: String) -> String {
        switch preset {
        case "standard": "Standard"
        case "sport": "Sport"
        case "kidney": "Kidney"
        case "hypertension": "Hypertension"
        case "diabetes": "Diabetes"
        case "everything": "Everything"
        default: "Custom"
        }
    }
    var presetMedicalBanner: String {
        "These are general-population values. Enter the targets your doctor or dietitian gave you."
    }
    var presetMedicalAction: String { "Enter my values" }
    var watchShown: String { "Watched" }
    var watchHidden: String { "Not watched" }
    var targetKindGoal: String { "goal" }
    var targetKindRange: String { "range" }
    var targetKindLimit: String { "limit" }
    var targetKindNone: String { "no target" }
    var targetEdit: String { "Edit" }
    var targetReset: String { "Reset to EFSA" }
    var targetResetAll: String { "Reset all to EFSA" }
    var targetOverridden: String { "set by you" }
    var targetMin: String { "Minimum" }
    var targetMax: String { "Maximum" }
    var targetCancel: String { "Cancel" }
    var targetEditHint: String { "Leave a field empty for a minimum only or a maximum only." }

    var ringLimit: String { "limit" }
    func ringUsual(_ value: String) -> String { "usual \(value)" }
    func coverage(_ known: Int, of total: Int) -> String { "based on \(known) of \(total) meals" }
    var dayDetailTitle: String { "Day detail" }
    var groupMacros: String { "Energy & macros" }
    var groupFats: String { "Fats" }
    var groupMinerals: String { "Minerals" }
    var groupVitamins: String { "Vitamins" }
    func statusName(_ status: ProgressStatus) -> String {
        switch status {
        case .noTarget: "no target"
        case .under: "below target"
        case .ok: "within target"
        case .over: "above target"
        }
    }
    func aboveUpperLimit(_ value: String) -> String { "above EFSA's safe upper level (\(value))" }
    var topContributors: String { "Main contributors" }
    var readWeekly: String { "Reads better over a week: see the week" }
    var unknownValue: String { "unknown" }
    var targetLabel: String { "Target" }
    var weekTitle: String { "Last 7 days" }
    func weekDaysWithData(_ count: Int) -> String { count == 1 ? "1 day with data" : "\(count) days with data" }
    var trendsTitle: String { "Trends" }
    func trendRange(_ days: Int) -> String { "\(days) d" }
    var trendTarget: String { "Target" }
    var trendTotal: String { "Total" }
    func nutrientName(_ key: String) -> String {
        switch key {
        case "energyKcal": "Energy"
        case "proteinG": "Protein"
        case "fatG": "Fat"
        case "carbohydratesG": "Carbs"
        case "fiberG": "Fiber"
        case "waterG": "Water"
        case "sugarsG": "Sugars"
        case "calciumMg": "Calcium"
        case "ironMg": "Iron"
        case "magnesiumMg": "Magnesium"
        case "sodiumMg": "Sodium"
        case "vitaminCMg": "Vitamin C"
        case "saturatedFatG": "Saturated fat"
        case "monounsaturatedFatG": "Monounsaturated fat"
        case "polyunsaturatedFatG": "Polyunsaturated fat"
        case "cholesterolMg": "Cholesterol"
        case "potassiumMg": "Potassium"
        case "phosphorusMg": "Phosphorus"
        case "zincMg": "Zinc"
        case "vitaminAUg": "Vitamin A"
        case "vitaminDUg": "Vitamin D"
        case "vitaminB6Mg": "Vitamin B6"
        case "vitaminB12Ug": "Vitamin B12"
        case "niacinMg": "Niacin (B3)"
        default: key
        }
    }
    var saltName: String { "Salt" }
    var saturatedFatShortName: String { "Sat. fat" }

    func valueKindName(_ kind: String) -> String {
        switch kind {
        case "pri": "PRI, population reference intake"
        case "ai": "AI, adequate intake"
        case "ri": "RI, reference intake range"
        case "ssi": "SSI, safe and sufficient intake"
        case "ul": "UL, tolerable upper intake level"
        case "ar_kcal", "ar": "AR, average requirement"
        default: kind
        }
    }
    var explanationSources: String { "Sources" }
    var explanationInputs: String { "Calculated with" }
    func explanationAge(_ age: Int, band: String) -> String { "Age \(age) (band \(band))" }
    func explanationPal(_ pal: String) -> String { "Physical activity level (PAL) \(pal)" }
    func explanationWeight(_ kg: String) -> String { "Weight \(kg) kg" }
    func explanationBasis(_ basis: CalculationBasis) -> String { "Basis: \(basisName(basis).lowercased())" }
    func explanationSituation(_ text: String) -> String { "Situation: \(text)" }
    var explanationChoicesTitle: String { "Our choices" }
    var explanationChoices: [String] {
        [
            "The PAL of each activity level: 1.4, 1.6, 1.8 and 2.0, EFSA's own grid.",
            "Zinc for a diet with 600 mg of phytate a day, EFSA's middle level.",
            "The \"average of both\" basis averages the female and male values.",
            "The weight used is the mean of your weigh-ins over the last 7 days.",
            "Salt is shown from sodium: salt (g) = sodium (mg) × 2.5 / 1000.",
        ]
    }
    func explanationProfileUpdated(_ date: String) -> String { "Profile last updated on \(date)" }
    var explanationOverriddenNote: String { "A value you entered; EFSA's value is still shown for information." }
    func ageBandLabel(from: Int, to: Int?) -> String { to.map { "\(from)–\($0) years" } ?? "\(from) years and over" }

    var weightTitle: String { "Weight" }
    var weightLog: String { "Log weight" }
    var weightKg: String { "Weight (kg)" }
    var weightDate: String { "Date" }
    var weightSave: String { "Save" }
    var weightEntries: String { "Entries" }
    var weightNone: String { "No entry yet." }
    var weightTrend: String { "Trend" }
    var weightMean: String { "7-day mean" }
}
