// SPDX-License-Identifier: MPL-2.0

import Testing

import PocketNutritionCore

/// The questionnaire's order and its "Vos objectifs" summary. Same cases as Android's
/// `TargetsQuestionnaireTest`.
@Suite("targets questionnaire")
struct TargetsQuestionnaireTests {

    private func walk(_ basis: CalculationBasis) -> [QuestionnaireStep] {
        var steps = [QuestionnaireStep.birthYear]
        while let next = steps.last?.next(basis: basis) { steps.append(next) }
        return steps
    }

    @Test("with the female basis every step is asked, weight and height second, the summary last")
    func femaleOrder() {
        #expect(walk(.female) == [.birthYear, .body, .basis, .situation, .activity, .summary])
    }

    @Test("with the male or average basis the situation is skipped, going forward and back")
    func otherBasesSkipSituation() {
        #expect(walk(.male) == [.birthYear, .body, .basis, .activity, .summary])
        #expect(walk(.average) == [.birthYear, .body, .basis, .activity, .summary])
        #expect(QuestionnaireStep.activity.previous(basis: .male) == .basis)
        #expect(QuestionnaireStep.activity.previous(basis: .female) == .situation)
        #expect(QuestionnaireStep.birthYear.previous(basis: .female) == nil)
        #expect(QuestionnaireStep.summary.next(basis: .female) == nil)
    }

    @Test("the questions are numbered out of five and the summary is not")
    func numbers() {
        #expect(QuestionnaireStep.questionCount(basis: .female) == 5)
        #expect(QuestionnaireStep.activity.number(basis: .female) == 5)
        #expect(QuestionnaireStep.situation.number(basis: .female) == 4)
        #expect(QuestionnaireStep.summary.number(basis: .female) == nil)
        // Without the situation step the numbers leave no gap: "Étape 3 sur 4", then "Étape 4 sur 4".
        for basis in [CalculationBasis.male, .average] {
            #expect(QuestionnaireStep.questionCount(basis: basis) == 4)
            #expect(QuestionnaireStep.basis.number(basis: basis) == 3)
            #expect(QuestionnaireStep.activity.number(basis: basis) == 4)
            #expect(QuestionnaireStep.summary.number(basis: basis) == nil)
        }
    }

    // MARK: - Summary

    private func row(_ key: String, kind: String, min: Double, unit: String, pal: Double? = nil) -> ReferenceRow {
        ReferenceRow(
            nutrient: key, nutrientKey: key, population: "Adults", populationDescription: "Adults", ageFrom: 18,
            ageTo: 999, ageUnit: "y", pal: pal, isMale: true, isFemale: true, valueKind: kind, valueMin: min,
            valueMax: min, isIncrement: false, unit: unit, sourceLink: "efsa/x")
    }

    private var table: [ReferenceRow] {
        [
            row("energyKcal", kind: "ar_kcal", min: 2500, unit: "kcal/day", pal: 1.6),
            row("proteinG", kind: "pri", min: 0.83, unit: "g/kg bw per day"),
        ]
    }

    private func answers(_ day: String, weightKg: Double, birthYear: Int = 1990) -> ProfileVersion {
        ProfileVersion(effectiveFrom: day, birthYear: birthYear, basis: .male, situation: .none, pal: 1.6, weightKg: weightKg)
    }

    private func protein(_ outcome: DayTargetsOutcome) -> Double? {
        outcome.targets.first { $0.nutrientKey == "proteinG" }?.min
    }

    @Test("the summary shows the answers' targets, in place of today's earlier answers")
    func summaryReplacesToday() {
        let earlier = [answers("2026-11-01", weightKg: 60), answers("2026-12-04", weightKg: 90)]
        let outcome = questionnaireSummary(
            answers: answers("2026-12-04", weightKg: 80), table: table, profiles: earlier, weights: [], overrides: [])
        #expect(protein(outcome) == 66)  // 0.83 x 80 = 66.4
        #expect(outcome.targets.map(\.nutrientKey).sorted() == ["energyKcal", "proteinG"])
    }

    @Test("the summary keeps the overrides and the weight log, as saving would")
    func summaryKeepsOverridesAndWeights() {
        let overrides = [OverrideVersion(effectiveFrom: "2026-11-01", values: ["sugarsG": TargetOverride(min: nil, max: 50)])]
        let outcome = questionnaireSummary(
            answers: answers("2026-12-04", weightKg: 80), table: table, profiles: [],
            weights: [WeightEntry(date: "2026-12-04", kg: 70)], overrides: overrides)
        #expect(protein(outcome) == 58)  // 0.83 x 70 = 58.1
        #expect(outcome.targets.contains { $0.nutrientKey == "sugarsG" && $0.overridden })
    }

    @Test("without the reference table the summary needs a connection; an infant is unsupported")
    func summaryOutcomes() {
        #expect(questionnaireSummary(
            answers: answers("2026-12-04", weightKg: 80), table: nil, profiles: [], weights: [], overrides: []) == .needsTable)
        let infant = questionnaireSummary(
            answers: answers("2026-12-04", weightKg: 8, birthYear: 2026), table: table, profiles: [], weights: [], overrides: [])
        guard case .unsupported = infant else {
            Issue.record("expected unsupported, got \(infant)")
            return
        }
    }
}
