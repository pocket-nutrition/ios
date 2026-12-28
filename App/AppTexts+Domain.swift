// SPDX-License-Identifier: MPL-2.0

import Foundation
import PocketNutritionCore
import PocketNutritionStrings

// Which text goes with which case of the app's own types. The words are the deck's: a function here only
// chooses between keys, so that a translator sees each case as its own entry.

// MARK: - Meal slots

extension AppTexts {
    func mealSlotName(_ slot: MealSlot) -> String {
        switch slot {
        case .breakfast: mealSlotsNameBreakfast
        case .lunch: mealSlotsNameLunch
        case .snack: mealSlotsNameSnack
        case .dinner: mealSlotsNameDinner
        }
    }

    func mealSlotAddTo(_ slot: MealSlot) -> String {
        switch slot {
        case .breakfast: mealSlotsAddToBreakfast
        case .lunch: mealSlotsAddToLunch
        case .snack: mealSlotsAddToSnack
        case .dinner: mealSlotsAddToDinner
        }
    }

    func mealSlotOptions(_ slot: MealSlot) -> String {
        switch slot {
        case .breakfast: mealSlotsOptionsBreakfast
        case .lunch: mealSlotsOptionsLunch
        case .snack: mealSlotsOptionsSnack
        case .dinner: mealSlotsOptionsDinner
        }
    }

    func mealSlotDelete(_ slot: MealSlot) -> String {
        switch slot {
        case .breakfast: mealSlotsDeleteBreakfast
        case .lunch: mealSlotsDeleteLunch
        case .snack: mealSlotsDeleteSnack
        case .dinner: mealSlotsDeleteDinner
        }
    }

    func mealSlotDeleteConfirm(_ slot: MealSlot) -> String {
        switch slot {
        case .breakfast: mealSlotsDeleteConfirmBreakfast
        case .lunch: mealSlotsDeleteConfirmLunch
        case .snack: mealSlotsDeleteConfirmSnack
        case .dinner: mealSlotsDeleteConfirmDinner
        }
    }

    func mealPageOpenA11y(_ slot: MealSlot) -> String {
        switch slot {
        case .breakfast: mealSlotsOpenBreakfast
        case .lunch: mealSlotsOpenLunch
        case .snack: mealSlotsOpenSnack
        case .dinner: mealSlotsOpenDinner
        }
    }

    /// "Souvent au déjeuner", the header of the foods often eaten in this slot.
    func recentsTitle(_ slot: MealSlot) -> String {
        switch slot {
        case .breakfast: mealSlotsUsuallyBreakfast
        case .lunch: mealSlotsUsuallyLunch
        case .snack: mealSlotsUsuallySnack
        case .dinner: mealSlotsUsuallyDinner
        }
    }

    func recentsYesterday(_ slot: MealSlot) -> String {
        switch slot {
        case .breakfast: mealSlotsYesterdayBreakfast
        case .lunch: mealSlotsYesterdayLunch
        case .snack: mealSlotsYesterdaySnack
        case .dinner: mealSlotsYesterdayDinner
        }
    }

    /// One line of an empty slot's offer: "Comme hier midi" or "Comme hier soir" when the slot offers
    /// yesterday's lunch and dinner, else "J'ai mangé la même chose qu'hier".
    func slotFoodYesterdayOffer(_ offer: YesterdayOffer) -> String {
        guard offer.namesSource else { return slotFoodsSameAsYesterday }
        return offer.source == .dinner ? slotFoodsSameAsLastNight : slotFoodsSameAsYesterdayLunch
    }

    func slotFoodRetry(_ reason: PendingReason, seconds: Int) -> String {
        switch reason {
        case .offline: slotFoodsRetryOffline(seconds)
        case .unreachable: slotFoodsRetryUnreachable(seconds)
        }
    }

    func slotFoodRetryA11y(_ reason: PendingReason) -> String {
        switch reason {
        case .offline: slotFoodsRetryOfflineA11y
        case .unreachable: slotFoodsRetryUnreachableA11y
        }
    }
}

// MARK: - Cooking and quantities

extension AppTexts {
    func cookingMethod(_ id: String) -> String {
        switch id {
        case "raw": cookingMethodsRaw
        case "boiled": cookingMethodsBoiled
        case "steamed": cookingMethodsSteamed
        case "grilled": cookingMethodsGrilled
        case "roasted": cookingMethodsRoasted
        case "fried": cookingMethodsFried
        default: cookingMethodsCookedGeneric
        }
    }

    /// The method inside a line, "150 g · grillé". Its own entries, because not every language lowercases a
    /// word there. Nil for a raw food, which the line does not mention.
    private func cookingMethodInline(_ id: String) -> String? {
        switch id {
        case "", "raw": nil
        case "boiled": cookingMethodsInlineBoiled
        case "steamed": cookingMethodsInlineSteamed
        case "grilled": cookingMethodsInlineGrilled
        case "roasted": cookingMethodsInlineRoasted
        case "fried": cookingMethodsInlineFried
        default: cookingMethodsInlineCookedGeneric
        }
    }

    func journalFoodDetail(quantity: Int, unit: String, method: String) -> String {
        guard let method = cookingMethodInline(method) else { return "\(quantity) \(unit)" }
        return journalDayFoodDetail(quantity: String(quantity), unit: unit, method: method)
    }

    func recentDetail(quantity: Double, portionUnit: String?, method: String) -> String {
        let amount = recentQuantityText(quantity, portionUnit: portionUnit)
        guard let method = cookingMethodInline(method) else { return amount }
        return recentsDetail(quantity: amount, method: method)
    }

    /// "(pesé avant cuisson)".
    func weighedInline(measuredState: String) -> String {
        measuredState == "cooked" ? ingredientCardWeighedAfter : ingredientCardWeighedBefore
    }

    func yieldHint(display: String, heavier: Bool) -> String {
        heavier ? yieldHintHeavier(display) : yieldHintLighter(display)
    }

    func dishPartsUnit(servings: Int) -> String {
        servings > 1 ? dishPartsOfServings(servings) : "×"
    }
}

// MARK: - Report sheet

extension AppTexts {
    /// What a field of the report sheet expects, by its code. Nil for a code this version does not know.
    func feedbackHelp(_ code: String) -> String? {
        switch code {
        case "energy", "protein", "fat", "carbs", "fiber": feedbackHelpNutrient
        case "other_nutrient": feedbackHelpOtherNutrient
        case "name_fr", "name_en": feedbackHelpName
        case "food_group": feedbackHelpFoodGroup
        case "aliases": feedbackHelpAliases
        case "wrong_ingredient": feedbackHelpWrongIngredient
        case "reference_weight": feedbackHelpReferenceWeight
        case "serving_unit": feedbackHelpServingUnit
        case "display_unit": feedbackHelpDisplayUnit
        case "serving_mode": feedbackHelpServingMode
        case "density": feedbackHelpDensity
        case "yield": feedbackHelpYield
        case "cooking_method": feedbackHelpCookingMethod
        case "raw_cooked": feedbackHelpRawCooked
        case "free": feedbackHelpFree
        default: nil
        }
    }

    func feedbackEatability(raw: Bool?, cooked: Bool?) -> String? {
        switch (raw, cooked) {
        case (true, true): feedbackEatenRawOrCooked
        case (true, _): feedbackEatenRaw
        case (false, _), (_, true): feedbackEatenCookedOnly
        default: nil
        }
    }

    func feedbackMeasuredState(_ state: String) -> String {
        state == "cooked" ? feedbackMeasuredCooked : feedbackMeasuredRaw
    }
}

// MARK: - Failures

extension AppTexts {
    /// What to show for a failed request: the message `errorsPrefix` then introduces. Anything that is not an
    /// `ApiError` keeps its own description, which no copy exists for.
    func failureText(_ failure: any Error) -> String {
        switch failure as? ApiError {
        case .offline: errorsOffline
        case .timedOut: errorsTimedOut
        case .unreachable: errorsUnreachable
        case .badStatus(let code): errorsBadStatus(code)
        case .malformedResponse: errorsMalformed
        case nil: "\(failure)"
        }
    }
}

// MARK: - Voice and photo

extension AppTexts {
    func journalCaptureTitle(isPhoto: Bool, stage: CaptureRowStage, time: String) -> String {
        switch stage {
        case .analysing: isPhoto ? journalCapturePhotoAnalysing(time) : journalCaptureDictationAnalysing(time)
        case .analysed: isPhoto ? journalCapturePhotoAnalysed(time) : journalCaptureDictationAnalysed(time)
        case .failed: isPhoto ? journalCapturePhotoFailed(time) : journalCaptureDictationFailed(time)
        }
    }

    func voiceDeleteBody(hasAudio: Bool, ready: Bool) -> String {
        if ready { return voiceDeleteBodyReady }
        return hasAudio ? voiceDeleteBodyAudio : voiceDeleteBody
    }
}

// MARK: - Vault

extension AppTexts {
    /// The wait is rounded up to a whole minute.
    func vaultTooManyAttempts(retryAfterSeconds seconds: Int?) -> String {
        seconds.map { vaultErrTooManyAttemptsRetry(max(1, ($0 + 59) / 60)) } ?? vaultErrTooManyAttempts
    }

    func vaultKit(host: String, username: String, passphrase: String?, recoveryKey: String) -> String {
        guard let passphrase else {
            return vaultKitTextNoPassphrase(host: host, username: username, recoveryKey: recoveryKey)
        }
        return vaultKitText(host: host, username: username, passphrase: passphrase, recoveryKey: recoveryKey)
    }

    func vaultTimeoutOption(_ timeout: VaultSessionTimeout) -> String {
        switch timeout {
        case .immediately: vaultTimeoutImmediately
        case .oneMinute: vaultTimeoutMinutes(1)
        case .fiveMinutes: vaultTimeoutMinutes(5)
        case .fifteenMinutes: vaultTimeoutMinutes(15)
        case .thirtyMinutes: vaultTimeoutMinutes(30)
        case .oneHour: vaultTimeoutHours(1)
        case .fourHours: vaultTimeoutHours(4)
        case .onRestart: vaultTimeoutOnRestart
        case .never: vaultTimeoutNever
        }
    }

    func vaultTimeoutAction(_ action: VaultTimeoutAction) -> String {
        switch action {
        case .lock: vaultTimeoutLock
        case .logOut: vaultTimeoutLogOut
        }
    }

    /// What changing the passphrase does, one line each.
    var vaultResetEffects: [String] {
        [vaultResetEffectNewKit, vaultResetEffectOtherDevices, vaultResetEffectOldKit, vaultResetEffectThisPhone]
    }
}

// MARK: - Daily targets

extension AppTexts {
    func targetsUnsupported(_ reason: UnsupportedTargetReason) -> String {
        switch reason {
        case .infant: targetsUnsupportedInfant
        case .pregnancyUnder18, .lactationUnder18: targetsUnsupportedUnder18
        }
    }

    func basisName(_ basis: CalculationBasis) -> String {
        switch basis {
        case .female: questionnaireBasisFemale
        case .male: questionnaireBasisMale
        case .average: questionnaireBasisAverage
        }
    }

    func situationName(_ situation: TargetSituation) -> String {
        switch situation {
        case .none: questionnaireSituationNone
        case .pregnant: questionnaireSituationPregnant
        case .lactating: questionnaireSituationLactating
        }
    }

    func trimesterName(_ trimester: Int) -> String {
        switch trimester {
        case 1: questionnaireTrimester1
        case 2: questionnaireTrimester2
        default: questionnaireTrimester3
        }
    }

    func lactationName(_ period: LactationPeriod) -> String {
        switch period {
        case .firstSixMonths: questionnaireLactationFirstSixMonths
        case .afterSixMonths: questionnaireLactationAfterSixMonths
        }
    }

    func activityName(_ level: ActivityLevel) -> String {
        switch level {
        case .sedentary: questionnaireActivitySedentary
        case .moderate: questionnaireActivityModerate
        case .active: questionnaireActivityActive
        case .veryActive: questionnaireActivityVeryActive
        }
    }

    func activityExample(_ level: ActivityLevel) -> String {
        switch level {
        case .sedentary: questionnaireExampleSedentary
        case .moderate: questionnaireExampleModerate
        case .active: questionnaireExampleActive
        case .veryActive: questionnaireExampleVeryActive
        }
    }

    func presetName(_ preset: String) -> String {
        switch preset {
        case "standard": presetsStandard
        case "sport": presetsSport
        case "kidney": presetsKidney
        case "hypertension": presetsHypertension
        case "diabetes": presetsDiabetes
        case "everything": presetsEverything
        default: presetsCustom
        }
    }

    func statusName(_ status: ProgressStatus) -> String {
        switch status {
        case .noTarget: targetsStatusNone
        case .under: targetsStatusUnder
        case .ok: targetsStatusOk
        case .over: targetsStatusOver
        }
    }

    func nutrientName(_ key: String) -> String {
        switch key {
        case "energyKcal": nutrientsNameEnergyKcal
        case "proteinG": nutrientsNameProteinG
        case "fatG": nutrientsNameFatG
        case "carbohydratesG": nutrientsNameCarbohydratesG
        case "fiberG": nutrientsNameFiberG
        case "waterG": nutrientsNameWaterG
        case "sugarsG": nutrientsNameSugarsG
        case "calciumMg": nutrientsNameCalciumMg
        case "ironMg": nutrientsNameIronMg
        case "magnesiumMg": nutrientsNameMagnesiumMg
        case "sodiumMg": nutrientsNameSodiumMg
        case "vitaminCMg": nutrientsNameVitaminCMg
        case "saturatedFatG": nutrientsNameSaturatedFatG
        case "monounsaturatedFatG": nutrientsNameMonounsaturatedFatG
        case "polyunsaturatedFatG": nutrientsNamePolyunsaturatedFatG
        case "cholesterolMg": nutrientsNameCholesterolMg
        case "potassiumMg": nutrientsNamePotassiumMg
        case "phosphorusMg": nutrientsNamePhosphorusMg
        case "zincMg": nutrientsNameZincMg
        case "vitaminAUg": nutrientsNameVitaminAUg
        case "vitaminDUg": nutrientsNameVitaminDUg
        case "vitaminB6Mg": nutrientsNameVitaminB6Mg
        case "vitaminB12Ug": nutrientsNameVitaminB12Ug
        case "niacinMg": nutrientsNameNiacinMg
        case "alcoholG": nutrientsNameAlcoholG
        default: key
        }
    }

    func valueKindName(_ kind: String) -> String {
        switch kind {
        case "pri": valueKindsPri
        case "ai": valueKindsAi
        case "ri": valueKindsRi
        case "ssi": valueKindsSsi
        case "ul": valueKindsUl
        case "ar_kcal", "ar": valueKindsAr
        default: kind
        }
    }

    func explanationBasis(_ basis: CalculationBasis) -> String {
        switch basis {
        case .female: explanationBasisFemale
        case .male: explanationBasisMale
        case .average: explanationBasisAverage
        }
    }

    var explanationChoices: [String] {
        [explanationChoicePal, explanationChoiceZinc, explanationChoiceBasis, explanationChoiceWeight, explanationChoiceSalt]
    }

    func ageBandLabel(from: Int, to: Int?) -> String {
        to.map { explanationAgeBand(from: from, to: $0) } ?? explanationAgeBandOpen(from)
    }
}

// MARK: - About

extension AppTexts {
    /// The data sources, each a Markdown paragraph with its own links.
    var aboutSources: [String] {
        [
            aboutSourceCiqual, aboutSourceMccance, aboutSourceUsda, aboutSourceBls,
            aboutSourceNevo, aboutSourceMatvaretabellen, aboutSourceLivsmedelsverket, aboutSourceFrida,
            aboutSourceFineli, aboutSourceIsgem, aboutSourceCrea, aboutSourceEfsaFcdb, aboutSourceFsanz,
            aboutSourceOpenFoodFacts, aboutSourceEfsa,
        ]
    }
}
