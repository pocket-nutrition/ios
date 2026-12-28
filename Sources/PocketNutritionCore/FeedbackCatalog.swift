// SPDX-License-Identifier: MPL-2.0

import PocketNutritionStrings

/// A text of the form, read in the language on screen: `texts[keyPath: error.label]`. The deck holds the words
/// (`feedback.category.*`, `feedback.error.*`, `feedback.placeholder.*`, `feedback.option.*`), this file the codes.
public typealias FeedbackLabel = KeyPath<AppTexts, String> & Sendable

/// One typed input a correction can take, and what it needs to render.
///
/// `.select`'s options and `.numberUnit`'s units are inline arrays: each error definition below points at the
/// `let` array it needs.
public enum FeedbackInputKind: Equatable, Sendable {
    case number(suffix: String?)
    case numberUnit(units: [String])
    case select(options: [FeedbackOption])
    case text(placeholder: FeedbackLabel?)
}

/// One choice in a `.select` input — a code the server allowlist knows, and its label.
public struct FeedbackOption: Equatable, Sendable, Identifiable {
    public var id: String { code }
    public let code: String
    public let label: FeedbackLabel

    public init(code: String, label: FeedbackLabel) {
        self.code = code
        self.label = label
    }
}

/// The current-value hint an error can carry, so the form can show what the app already believes
/// next to the field asking whether that is wrong. The first five mirror `feedbackCatalog.ts`'s
/// `CurrentValueHint` and resolve from data the row already holds locally (the `MealIngredient` from
/// `/ingredients/search`). The rest are this client's own addition — a hint has no wire meaning, it is
/// never sent to the server, only `category`+`code`+`value`+`unit` are — so extending this enum beyond
/// the shared deck's five is safe and does not need mirroring back into the TS catalog.
/// They resolve from a `GET /ingredients/{id}` fetch instead, because neither the raw nutrient profile
/// nor the canonical name/food group are present on a search-result row.
public enum FeedbackCurrentValueHint: String, Equatable, Sendable {
    case referenceWeight = "reference_weight"
    case displayUnit = "display_unit"
    case servingUnits = "serving_units"
    case rawCooked = "raw_cooked"
    case cookingMethod = "cooking_method"
    case energy
    case protein
    case fat
    case carbs
    case fiber
    case nameFr = "name_fr"
    case nameEn = "name_en"
    case foodGroup = "food_group"
    /// The cooked/raw weight ratio the app applies for the row's cooking method (`resolveYieldFactor`).
    case yieldFactor = "yield"
}

/// One specific, reportable error within a category — "Poids de référence", not just "Mesures".
public struct FeedbackErrorDef: Equatable, Sendable, Identifiable {
    public var id: String { code }
    /// Part of the server's allowlist together with the owning category's code. Never paraphrase or invent one, or the submission is rejected with 400.
    public let code: String
    public let label: FeedbackLabel
    public let input: FeedbackInputKind
    public let hint: FeedbackCurrentValueHint?

    public init(code: String, label: FeedbackLabel, input: FeedbackInputKind, hint: FeedbackCurrentValueHint? = nil) {
        self.code = code
        self.label = label
        self.input = input
        self.hint = hint
    }
}

/// One group of related errors in the guided feedback form — "Valeurs nutritionnelles", "Cuisson", …
public struct FeedbackCategory: Equatable, Sendable, Identifiable {
    public var id: String { code }
    /// Same allowlist rule as `FeedbackErrorDef.code`.
    public let code: String
    public let label: FeedbackLabel
    public let errors: [FeedbackErrorDef]

    public init(code: String, label: FeedbackLabel, errors: [FeedbackErrorDef]) {
        self.code = code
        self.label = label
        self.errors = errors
    }
}

/// The guided-correction taxonomy behind "Signaler une imprécision": five categories of common
/// mistakes, each listing specific errors, each with the input its value needs.
///
/// The codes and their order are written here; the words are the deck's. The codes are those
/// `pocket-nutrition-sandbox/src/lib/feedbackCatalog.ts` transcribes into TypeScript, so all three
/// clients report against the identical codes the server's `FeedbackController` allowlists.
public enum FeedbackCatalog {

    // MARK: - Option lists
    //
    // The words are the deck's `feedback.option.<list>.*`.

    /// Mirrors `pocket-nutrition/knowledge/serving_unit_types.yaml`. A closed vocabulary — do not
    /// extend it client-side.
    public static let servingUnits: [FeedbackOption] = [
        FeedbackOption(code: "pinch", label: \.feedbackOptionServingUnitPinch),
        FeedbackOption(code: "teaspoon", label: \.feedbackOptionServingUnitTeaspoon),
        FeedbackOption(code: "tablespoon", label: \.feedbackOptionServingUnitTablespoon),
        FeedbackOption(code: "cup", label: \.feedbackOptionServingUnitCup),
        FeedbackOption(code: "handful", label: \.feedbackOptionServingUnitHandful),
        FeedbackOption(code: "small_handful", label: \.feedbackOptionServingUnitSmallHandful),
        FeedbackOption(code: "glass", label: \.feedbackOptionServingUnitGlass),
    ]

    /// Mirrors the `food_group` enum in `ingredient.schema.json`. `FoodGroupIcon.swift` maps the
    /// same 21 codes to an emoji.
    public static let foodGroups: [FeedbackOption] = [
        FeedbackOption(code: "meat", label: \.feedbackOptionFoodGroupMeat),
        FeedbackOption(code: "fish", label: \.feedbackOptionFoodGroupFish),
        FeedbackOption(code: "shellfish", label: \.feedbackOptionFoodGroupShellfish),
        FeedbackOption(code: "vegetable", label: \.feedbackOptionFoodGroupVegetable),
        FeedbackOption(code: "cereal", label: \.feedbackOptionFoodGroupCereal),
        FeedbackOption(code: "dairy", label: \.feedbackOptionFoodGroupDairy),
        FeedbackOption(code: "beverage", label: \.feedbackOptionFoodGroupBeverage),
        FeedbackOption(code: "egg", label: \.feedbackOptionFoodGroupEgg),
        FeedbackOption(code: "fat", label: \.feedbackOptionFoodGroupFat),
        FeedbackOption(code: "fruit", label: \.feedbackOptionFoodGroupFruit),
        FeedbackOption(code: "legume", label: \.feedbackOptionFoodGroupLegume),
        FeedbackOption(code: "nut_seed", label: \.feedbackOptionFoodGroupNutSeed),
        FeedbackOption(code: "spice_herb", label: \.feedbackOptionFoodGroupSpiceHerb),
        FeedbackOption(code: "sweetener", label: \.feedbackOptionFoodGroupSweetener),
        FeedbackOption(code: "baked_good", label: \.feedbackOptionFoodGroupBakedGood),
        FeedbackOption(code: "sauce", label: \.feedbackOptionFoodGroupSauce),
        FeedbackOption(code: "processed_meat", label: \.feedbackOptionFoodGroupProcessedMeat),
        FeedbackOption(code: "prepared_dish", label: \.feedbackOptionFoodGroupPreparedDish),
        FeedbackOption(code: "seaweed", label: \.feedbackOptionFoodGroupSeaweed),
        FeedbackOption(code: "alcohol", label: \.feedbackOptionFoodGroupAlcohol),
        FeedbackOption(code: "other", label: \.feedbackOptionFoodGroupOther),
    ]

    /// Lowercase forms, used in this form only. `cookingMethods.*` has the capitalised forms the
    /// method picker uses — a different string for a different control, not a duplicate to collapse.
    public static let cookingMethodsLowercase: [FeedbackOption] = [
        FeedbackOption(code: "raw", label: \.feedbackOptionCookingMethodRaw),
        FeedbackOption(code: "boiled", label: \.feedbackOptionCookingMethodBoiled),
        FeedbackOption(code: "steamed", label: \.feedbackOptionCookingMethodSteamed),
        FeedbackOption(code: "grilled", label: \.feedbackOptionCookingMethodGrilled),
        FeedbackOption(code: "roasted", label: \.feedbackOptionCookingMethodRoasted),
        FeedbackOption(code: "fried", label: \.feedbackOptionCookingMethodFried),
        FeedbackOption(code: "cooked", label: \.feedbackOptionCookingMethodCooked),
    ]

    public static let servingModes: [FeedbackOption] = [
        FeedbackOption(code: "item", label: \.feedbackOptionServingModeItem),
        FeedbackOption(code: "weight", label: \.feedbackOptionServingModeWeight),
        FeedbackOption(code: "volume", label: \.feedbackOptionServingModeVolume),
        FeedbackOption(code: "measure", label: \.feedbackOptionServingModeMeasure),
    ]

    public static let displayUnits: [FeedbackOption] = [
        FeedbackOption(code: "g", label: \.feedbackOptionDisplayUnitG),
        FeedbackOption(code: "ml", label: \.feedbackOptionDisplayUnitMl),
    ]

    public static let rawCooked: [FeedbackOption] = [
        FeedbackOption(code: "raw", label: \.feedbackOptionRawCookedRaw),
        FeedbackOption(code: "cooked", label: \.feedbackOptionRawCookedCooked),
        FeedbackOption(code: "both", label: \.feedbackOptionRawCookedBoth),
    ]

    // MARK: - Categories

    public static let categories: [FeedbackCategory] = [
        FeedbackCategory(
            code: "nutrition",
            label: \.feedbackCategoryNutrition,
            errors: [
                FeedbackErrorDef(code: "energy", label: \.feedbackErrorEnergy, input: .number(suffix: "kcal"), hint: .energy),
                FeedbackErrorDef(code: "protein", label: \.feedbackErrorProtein, input: .number(suffix: "g"), hint: .protein),
                FeedbackErrorDef(code: "fat", label: \.feedbackErrorFat, input: .number(suffix: "g"), hint: .fat),
                FeedbackErrorDef(code: "carbs", label: \.feedbackErrorCarbs, input: .number(suffix: "g"), hint: .carbs),
                FeedbackErrorDef(code: "fiber", label: \.feedbackErrorFiber, input: .number(suffix: "g"), hint: .fiber),
                FeedbackErrorDef(
                    code: "other_nutrient",
                    label: \.feedbackErrorOtherNutrient,
                    input: .text(placeholder: \AppTexts.feedbackPlaceholderOtherNutrient)
                ),
            ]
        ),
        FeedbackCategory(
            code: "identity",
            label: \.feedbackCategoryIdentity,
            errors: [
                FeedbackErrorDef(
                    code: "name_fr",
                    label: \.feedbackErrorNameFr,
                    input: .text(placeholder: \AppTexts.feedbackPlaceholderNameFr),
                    hint: .nameFr
                ),
                FeedbackErrorDef(
                    code: "name_en",
                    label: \.feedbackErrorNameEn,
                    input: .text(placeholder: \AppTexts.feedbackPlaceholderNameEn),
                    hint: .nameEn
                ),
                FeedbackErrorDef(
                    code: "food_group",
                    label: \.feedbackErrorFoodGroup,
                    input: .select(options: foodGroups),
                    hint: .foodGroup
                ),
                FeedbackErrorDef(
                    code: "aliases",
                    label: \.feedbackErrorAliases,
                    input: .text(placeholder: \AppTexts.feedbackPlaceholderAliases)
                ),
                FeedbackErrorDef(
                    code: "wrong_ingredient",
                    label: \.feedbackErrorWrongIngredient,
                    input: .text(placeholder: \AppTexts.feedbackPlaceholderWrongIngredient)
                ),
            ]
        ),
        FeedbackCategory(
            code: "measures",
            label: \.feedbackCategoryMeasures,
            errors: [
                FeedbackErrorDef(
                    code: "reference_weight",
                    label: \.feedbackErrorReferenceWeight,
                    input: .numberUnit(units: ["g", "ml"]),
                    hint: .referenceWeight
                ),
                FeedbackErrorDef(
                    code: "serving_unit",
                    label: \.feedbackErrorServingUnit,
                    input: .select(options: servingUnits),
                    hint: .servingUnits
                ),
                FeedbackErrorDef(
                    code: "display_unit",
                    label: \.feedbackErrorDisplayUnit,
                    input: .select(options: displayUnits),
                    hint: .displayUnit
                ),
                FeedbackErrorDef(
                    code: "serving_mode",
                    label: \.feedbackErrorServingMode,
                    input: .select(options: servingModes)
                ),
                FeedbackErrorDef(code: "density", label: \.feedbackErrorDensity, input: .number(suffix: "g/ml")),
            ]
        ),
        FeedbackCategory(
            code: "cooking",
            label: \.feedbackCategoryCooking,
            errors: [
                FeedbackErrorDef(
                    code: "yield", label: \.feedbackErrorYield, input: .number(suffix: "%"), hint: .yieldFactor
                ),
                FeedbackErrorDef(
                    code: "cooking_method",
                    label: \.feedbackErrorCookingMethod,
                    input: .select(options: cookingMethodsLowercase),
                    hint: .cookingMethod
                ),
                FeedbackErrorDef(
                    code: "raw_cooked",
                    label: \.feedbackErrorRawCooked,
                    input: .select(options: rawCooked),
                    hint: .rawCooked
                ),
            ]
        ),
        FeedbackCategory(
            code: "other",
            label: \.feedbackCategoryOther,
            errors: [
                FeedbackErrorDef(
                    code: "free",
                    label: \.feedbackErrorFree,
                    input: .text(placeholder: \AppTexts.feedbackPlaceholderFree)
                )
            ]
        ),
    ]
}
