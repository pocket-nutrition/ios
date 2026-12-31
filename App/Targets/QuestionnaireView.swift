// SPDX-License-Identifier: MPL-2.0

import PocketNutritionCore
import PocketNutritionStrings
import SwiftUI

/// The optional questionnaire (spec 05 §4): five short steps and the "Vos objectifs" summary, with "Skip,
/// I'll enter my own values" on each, in the order of Core's `QuestionnaireStep` (Android asks the same). It
/// asks only what changes the numbers, never a gender. Saving appends a profile version dated today (or
/// replaces today's); an unsupported profile is still saved, with a pointer to a professional.
struct QuestionnaireView: View {
    @Environment(\.pnTheme) private var theme
    @Environment(\.pnGround) private var ground
    @Environment(\.pnHeader) private var header

    private static let sidePadding: CGFloat = 20
    /// Under the step's question, down to where the band ends.
    private static let titleGap: CGFloat = 10
    @Environment(TargetsStore.self) private var targets
    @Environment(ReferenceIntakesStore.self) private var reference
    @Environment(\.dismiss) private var dismiss

    @State private var step: QuestionnaireStep = .birthYear
    @State private var birthYear = Calendar.current.component(.year, from: Date()) - 30
    @State private var heightText = ""
    @State private var weightText = ""
    @State private var basis: CalculationBasis = .average
    @State private var postmenopausal = false
    @State private var situation: TargetSituation = .none
    @State private var trimester = 1
    @State private var lactation: LactationPeriod = .firstSixMonths
    @State private var activity: ActivityLevel = .moderate
    @State private var isSkipping = false
    @State private var didLoad = false

    private var currentYear: Int { Calendar.current.component(.year, from: Date()) }
    private var age: Int { currentYear - birthYear }
    private var weightKg: Double? { parse(weightText).flatMap { (20...400).contains($0) ? $0 : nil } }
    private var asksMenopause: Bool { basis != .male && age >= 40 }

    var body: some View {
        let s = Strings.active
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    content(s)
                }
                .padding(Self.sidePadding)
                .frame(maxWidth: .infinity, alignment: .leading)
                .pnHeaderBand(overlapsCard: false)
            }
            .pnScreen()
            .pnSheetBar()
            .navigationTitle(s.targetsSetMine)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                PnBarControls {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(s.targetsCancel) { dismiss() }.pnBarControl()
                    }
                }
            }
            .safeAreaInset(edge: .bottom) { footer(s) }
            .navigationDestination(isPresented: $isSkipping) { TargetsScreen() }
            .onAppear(perform: loadLatest)
            .task { await reference.refreshIfStale() }
        }
    }

    @ViewBuilder
    private func content(_ s: AppTexts) -> some View {
        switch step {
        case .birthYear:
            title(s.questionnaireBirthYear)
            Picker(s.questionnaireBirthYear, selection: $birthYear) {
                ForEach((1920...currentYear).reversed(), id: \.self) { Text(String($0)).tag($0) }
            }
            .pickerStyle(.wheel)
            .accessibilityIdentifier("q-birth-year")
        case .body:
            title(s.questionnaireBody)
            field(s.questionnaireWeight, text: $weightText, id: "q-weight")
            field(s.questionnaireHeight, text: $heightText, id: "q-height")
            note(s.questionnaireHeightNote)
        case .basis:
            title(s.questionnaireBasis)
            note(s.questionnaireBasisNote)
            choices(CalculationBasis.allCases, selection: $basis) { s.basisName($0) }
            if asksMenopause {
                Toggle(s.questionnairePostmenopausal, isOn: $postmenopausal).tint(theme.actionBackground).padding(14).pnCard()
            }
        case .situation:
            title(s.questionnaireSituation)
            choices(TargetSituation.allCases, selection: $situation) { s.situationName($0) }
            if situation == .pregnant {
                Picker(s.questionnaireTrimester, selection: $trimester) {
                    ForEach(1...3, id: \.self) { Text(s.trimesterName($0)).tag($0) }
                }
                .pickerStyle(.segmented)
            }
            if situation == .lactating {
                Picker(s.questionnaireLactation, selection: $lactation) {
                    ForEach(LactationPeriod.allCases, id: \.self) { Text(s.lactationName($0)).tag($0) }
                }
                .pickerStyle(.segmented)
            }
        case .activity:
            title(s.questionnaireActivity)
            choices(ActivityLevel.allCases, selection: $activity) { level in
                "\(s.activityName(level)) — \(s.activityExample(level))"
            }
        case .summary:
            title(s.questionnairePreview)
            summary(s)
        }
    }

    private func footer(_ s: AppTexts) -> some View {
        VStack(spacing: 8) {
            if step == .summary {
                Button(s.questionnaireSave) { save() }.buttonStyle(PrimaryButtonStyle()).accessibilityIdentifier("q-save")
            } else {
                Button(s.questionnaireNext) { advance() }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(step == .body && weightKg == nil)
                    .accessibilityIdentifier("q-next")
            }
            HStack {
                if step != .birthYear {
                    Button(s.questionnaireBack) { back() }
                }
                Spacer()
                Button(s.questionnaireSkip) { isSkipping = true }
            }
            .font(.footnote.weight(.medium))
            .foregroundStyle(theme.foregroundSoft)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(ground)
    }

    // MARK: - Summary

    private var profileVersion: ProfileVersion {
        ProfileVersion(
            effectiveFrom: targets.today, birthYear: birthYear, basis: basis,
            situation: basis == .female ? situation : .none,
            trimester: basis == .female && situation == .pregnant ? trimester : nil,
            lactation: basis == .female && situation == .lactating ? lactation : nil,
            postmenopausal: asksMenopause ? postmenopausal : nil,
            pal: activity.pal, weightKg: weightKg ?? 0,
            heightCm: parse(heightText).flatMap { (50...260).contains($0) ? $0 : nil })
    }

    /// "Vos objectifs", as on Android: every target the answers give, as saving them would make them, each
    /// with its value and kind; a note instead when the table is missing or the profile is not covered.
    @ViewBuilder
    private func summary(_ s: AppTexts) -> some View {
        let lang = LanguageSettings.shared.effective
        let outcome = questionnaireSummary(
            answers: profileVersion, table: reference.rows, profiles: targets.profiles,
            weights: targets.weightEntries, overrides: targets.overrides)
        switch outcome {
        case .needsTable:
            note(s.targetsNeedConnection)
        case .unsupported(let reason, _):
            note(s.targetsUnsupported(reason))
        case .none, .targets:
            note(s.questionnairePreviewBody)
            VStack(alignment: .leading, spacing: 10) {
                ForEach(outcome.targets, id: \.nutrientKey) { target in
                    HStack(alignment: .firstTextBaseline) {
                        Text(NutrientDisplay.ringName(target.nutrientKey, s))
                            .font(.subheadline)
                            .foregroundStyle(theme.foreground)
                        Spacer(minLength: 8)
                        Text("\(NutrientDisplay.targetText(target, lang: lang)) · \(NutrientDisplay.kind(target, s))")
                            .font(.footnote)
                            .foregroundStyle(theme.foregroundSoft)
                            .monospacedDigit()
                            .multilineTextAlignment(.trailing)
                    }
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .pnCard()
        }
    }

    // MARK: - Navigation

    private func advance() {
        step = step.next(basis: basis) ?? .summary
    }

    private func back() {
        step = step.previous(basis: basis) ?? .birthYear
    }

    private func save() {
        guard weightKg != nil else { return }
        targets.saveProfile(profileVersion)
        dismiss()
    }

    private func loadLatest() {
        guard !didLoad else { return }
        didLoad = true
        guard let latest = targets.latestProfile else { return }
        birthYear = latest.birthYear
        weightText = formatNumber(latest.weightKg, lang: LanguageSettings.shared.effective)
        heightText = latest.heightCm.map { formatNumber($0, lang: LanguageSettings.shared.effective) } ?? ""
        basis = latest.basis
        postmenopausal = latest.postmenopausal ?? false
        situation = latest.situation
        trimester = latest.trimester ?? 1
        lactation = latest.lactation ?? .firstSixMonths
        activity = ActivityLevel.allCases.first { $0.pal == latest.pal } ?? .moderate
    }

    // MARK: - Building blocks

    /// The step's question, which closes the header: the band continues behind it, and behind the step count
    /// above it.
    private func title(_ text: String) -> some View {
        let s = Strings.active
        return VStack(alignment: .leading, spacing: 18) {
            if let number = step.number(basis: basis) {
                Text(s.questionnaireStep(step: number, total: QuestionnaireStep.questionCount(basis: basis)))
                    .font(.caption.weight(.semibold)).foregroundStyle(header.foregroundSoft)
            }
            Text(text).font(.title3.weight(.semibold)).foregroundStyle(header.tint)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .pnHeaderBlock(bleed: Self.sidePadding, below: Self.titleGap)
    }

    private func note(_ text: String) -> some View {
        Text(text).font(.footnote).foregroundStyle(theme.foregroundSoft).fixedSize(horizontal: false, vertical: true)
    }

    private func field(_ label: String, text: Binding<String>, id: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.footnote.weight(.medium)).foregroundStyle(theme.foregroundSoft)
            TextField(label, text: text)
                .keyboardType(.decimalPad)
                .padding(12)
                .pnInput(focused: false)
                .accessibilityIdentifier(id)
        }
    }

    private func choices<T: Hashable>(_ options: [T], selection: Binding<T>, label: @escaping (T) -> String) -> some View {
        VStack(spacing: 8) {
            ForEach(options, id: \.self) { option in
                Button {
                    selection.wrappedValue = option
                } label: {
                    HStack {
                        Text(label(option)).multilineTextAlignment(.leading)
                        Spacer()
                        Image(systemName: selection.wrappedValue == option ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(selection.wrappedValue == option ? theme.accent : theme.hairline)
                    }
                    .font(.subheadline)
                    .foregroundStyle(theme.foreground)
                    .padding(14)
                    .frame(maxWidth: .infinity)
                    .pnCard()
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func parse(_ text: String) -> Double? {
        Double(text.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces))
    }
}
