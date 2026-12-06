// SPDX-License-Identifier: MPL-2.0

/// The steps of the daily-targets questionnaire (spec 05 §4), in the order both apps ask them: birth year,
/// weight then height, the calculation basis, the situation (only with the female basis), activity, then the
/// "Vos objectifs" summary. Same steps and rule as Android's `QuestionnaireStep`.
public enum QuestionnaireStep: Int, CaseIterable, Sendable {
    case birthYear = 1, body, basis, situation, activity, summary

    /// How many questions the basis asks ("Étape n sur 5"): the situation is only asked with the female basis.
    public static func questionCount(basis: CalculationBasis) -> Int { basis == .female ? 5 : 4 }

    /// The step's number among the questions the basis asks, so a skipped situation leaves no gap; nil for
    /// the summary.
    public func number(basis: CalculationBasis) -> Int? {
        switch self {
        case .summary: return nil
        case .activity where basis != .female: return rawValue - 1
        default: return rawValue
        }
    }

    /// The step after this one; pregnancy and breastfeeding are only asked with the female basis. Nil after
    /// the summary.
    public func next(basis: CalculationBasis) -> QuestionnaireStep? {
        guard let next = QuestionnaireStep(rawValue: rawValue + 1) else { return nil }
        return next == .situation && basis != .female ? .activity : next
    }

    /// The step before this one, skipping the situation as `next` does. Nil on the first step.
    public func previous(basis: CalculationBasis) -> QuestionnaireStep? {
        guard let previous = QuestionnaireStep(rawValue: rawValue - 1) else { return nil }
        return previous == .situation && basis != .female ? .basis : previous
    }
}

/// What the summary step shows: the targets the answers give from their day on, as saving them would make
/// them — today's profile replaced by the answers (or the answers added), the weight log and the overrides
/// still applying. Android's questionnaire `Preview` computes the same.
public func questionnaireSummary(
    answers: ProfileVersion, table: [ReferenceRow]?, profiles: [ProfileVersion], weights: [WeightEntry],
    overrides: [OverrideVersion]
) -> DayTargetsOutcome {
    var saved = profiles.filter { $0.effectiveFrom != answers.effectiveFrom }
    saved.append(answers)
    saved.sort { $0.effectiveFrom < $1.effectiveFrom }
    return targetsForDay(
        table: table, profiles: saved, weights: weights, overrides: overrides, day: answers.effectiveFrom)
}
