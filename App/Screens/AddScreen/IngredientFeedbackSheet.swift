// SPDX-License-Identifier: MPL-2.0

import SwiftUI
import PocketNutritionCore
import PocketNutritionStrings

/// The guided-correction form behind a meal row's "Signaler": pick a category, pick the specific error,
/// type the corrected value, repeat for as many fields as apply, then an optional free comment.
struct IngredientFeedbackSheet: View {
    @Environment(\.pnTheme) private var theme
    @Environment(\.pnGround) private var ground
    let row: MealIngredient
    @Environment(\.dismiss) private var dismiss

    @State private var expandedFeedbackDraft: (category: String, error: FeedbackErrorDef)?
    @State private var feedbackDraftValue = ""
    @State private var feedbackDraftUnit = ""
    @State private var feedbackCorrections: [FeedbackCorrection] = []
    @State private var feedbackComment = ""
    @State private var feedbackStatus: FeedbackSubmitStatus = .idle
    /// A report needs a vault account: without one the sheet says so instead of showing the form.
    @State private var hasAccount = ReportSender.hasAccount
    @State private var isShowingVault = false
    /// Fetched once per sheet presentation, purely to enrich `feedbackCurrentValue`'s hints for the
    /// nutrition/identity categories — `MealIngredient` carries neither a raw nutrient profile nor the
    /// canonical name/food group, only what `/ingredients/search` returns. `nil` (fetch still pending,
    /// failed, or the id is unknown) just means those hints stay absent; the form works either way.
    @State private var fetchedIngredientDetail: IngredientDetail?

    private enum FeedbackSubmitStatus: Equatable {
        case idle
        case sending
        case done
        case error(ReportRefusal)

        var isError: Bool {
            if case .error = self { return true }
            return false
        }
    }

    var body: some View { feedbackSheet }

    // MARK: - The feedback sheet

    /// Guided-correction form behind "Signaler": pick a category, pick the specific error, type the
    /// corrected value, repeat for as many fields as apply, then an optional free comment. Ports
    /// `FeedbackDialog.tsx`'s category → error → typed-input flow onto `List`/`DisclosureGroup` rather
    /// than the sandbox's own accordion markup — a `DisclosureGroup` already gives each category
    /// independent expand/collapse state for free, so nothing here tracks which one is open.
    private var feedbackSheet: some View {
        NavigationStack {
            Group {
                if !hasAccount {
                    accountNeededView
                } else if feedbackStatus == .done {
                    feedbackSuccessView
                } else {
                    feedbackFormView
                }
            }
            .navigationTitle(Strings.active.feedbackTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(Strings.active.feedbackClose) { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        // Runs once per presentation (SwiftUI re-runs `.task` each time this view appears, and cancels
        // it on dismiss) — best-effort only, so a slow or failed fetch never blocks the form itself.
        .task { await loadIngredientDetail() }
        // Back from the vault screen, the form opens at once if an account was created or logged in to.
        .sheet(isPresented: $isShowingVault, onDismiss: { hasAccount = ReportSender.hasAccount }) { VaultView().pnSheet() }
    }

    private var accountNeededView: some View {
        VStack(spacing: 12) {
            Text(Strings.active.feedbackAccountTitle)
                .font(.headline)
                .foregroundStyle(theme.foreground)
            Text(Strings.active.feedbackAccountBody)
                .multilineTextAlignment(.center)
                .foregroundStyle(theme.foregroundSoft)
            Button(Strings.active.feedbackAccountAction) { isShowingVault = true }
                .buttonStyle(PrimaryButtonStyle())
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(ground.ignoresSafeArea())
    }

    private func loadIngredientDetail() async {
        fetchedIngredientDetail = try? await PocketNutritionApi.shared.ingredientDetail(row.ingredientId)
    }

    private var feedbackSuccessView: some View {
        VStack(spacing: 12) {
            Image(systemName: "checkmark.circle.fill")
                .font(.largeTitle)
                .foregroundStyle(theme.tint)
            Text(Strings.active.feedbackSuccess)
                .multilineTextAlignment(.center)
                .foregroundStyle(theme.foreground)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var feedbackFormView: some View {
        List {
            Section {
                DisclosureGroup(Strings.active.feedbackCurrentDataTitle) { feedbackCurrentData }
            }

            if !feedbackCorrections.isEmpty {
                Section(Strings.active.feedbackPendingTitle) {
                    ForEach(Array(feedbackCorrections.enumerated()), id: \.offset) { index, correction in
                        HStack {
                            Text(feedbackCorrectionSummary(correction))
                                .font(.caption)
                                .foregroundStyle(theme.foreground)
                            Spacer()
                            Button {
                                feedbackCorrections.remove(at: index)
                                if feedbackStatus.isError { feedbackStatus = .idle }
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(theme.foregroundSoft)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(Strings.active.feedbackRemoveCorrection)
                        }
                    }
                }
            }

            Section(Strings.active.feedbackIntro) {
                ForEach(FeedbackCatalog.categories) { category in
                    DisclosureGroup(Self.feedbackText(category.label)) {
                        ForEach(category.errors) { error in
                            feedbackErrorRow(category: category, error: error)
                        }
                    }
                }
            }

            Section {
                TextField(Strings.active.feedbackComment, text: $feedbackComment, axis: .vertical)
                    .lineLimit(2...4)
                    .onChange(of: feedbackComment) {
                        if feedbackStatus.isError { feedbackStatus = .idle }
                    }
            } header: {
                Text(Strings.active.feedbackComment)
            } footer: {
                Text(Strings.active.feedbackPrivacyNote)
            }

            Section {
                Button {
                    Task { await submitFeedback() }
                } label: {
                    HStack {
                        Spacer()
                        if feedbackStatus == .sending {
                            ProgressView()
                        } else {
                            Text(Strings.active.feedbackSubmit)
                        }
                        Spacer()
                    }
                }
                .disabled(!canSendFeedback)

                if case .error(let refusal) = feedbackStatus {
                    Text(Strings.active.reportRefusalText(refusal))
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }
        }
    }

    /// One reportable field within an expanded category: its label, the current-value hint when it has
    /// one, and — once tapped — the typed input matching `error.input`'s kind plus an "Ajouter" step
    /// that appends a `FeedbackCorrection` to the pending list. Mirrors `FeedbackDialog.tsx`'s per-error
    /// row and its `DraftInput`.
    private func feedbackErrorRow(category: FeedbackCategory, error: FeedbackErrorDef) -> some View {
        let isActive = expandedFeedbackDraft?.category == category.code && expandedFeedbackDraft?.error.code == error.code
        let hint = feedbackCurrentValue(for: error.hint)
        return VStack(alignment: .leading, spacing: 6) {
            Button {
                selectFeedbackError(category: category.code, error: error)
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(Self.feedbackText(error.label))
                            .foregroundStyle(theme.foreground)
                        if let hint {
                            Text(Strings.active.feedbackCurrent(hint))
                                .font(.caption2)
                                .foregroundStyle(theme.foregroundSoft)
                        }
                        if isActive, let help = Strings.active.feedbackHelp(error.code) {
                            Text(help)
                                .font(.caption)
                                .foregroundStyle(theme.foregroundSoft)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    Spacer()
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isActive {
                feedbackDraftInput(for: error)
            }
        }
    }

    @ViewBuilder
    private func feedbackDraftInput(for error: FeedbackErrorDef) -> some View {
        let t = Strings.active
        VStack(alignment: .leading, spacing: 8) {
            feedbackDraftField(for: error)
            HStack {
                Spacer()
                Button(t.feedbackAdd) { addFeedbackCorrection() }
                    .buttonStyle(.borderedProminent)
                    .disabled(feedbackDraftValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(.leading, 8)
    }

    private static func feedbackText(_ label: FeedbackLabel) -> String { Strings.active[keyPath: label] }

    /// The typed input, labelled "Correct value" rather than repeating the field name just above it.
    @ViewBuilder
    private func feedbackDraftField(for error: FeedbackErrorDef) -> some View {
        let label = Strings.active.feedbackCorrectValue
        HStack(spacing: 8) {
            switch error.input {
            case .select(let options):
                Text(label).font(.caption).foregroundStyle(theme.foregroundSoft)
                Spacer()
                Picker(label, selection: $feedbackDraftValue) {
                    ForEach(options) { option in
                        Text(Self.feedbackText(option.label)).tag(option.code)
                    }
                }
                .pickerStyle(.menu)
                .labelsHidden()
            case .numberUnit(let units):
                TextField(label, text: $feedbackDraftValue)
                    .keyboardType(.decimalPad)
                    .textFieldStyle(.roundedBorder)
                Picker(Strings.active.feedbackUnitAria, selection: $feedbackDraftUnit) {
                    ForEach(units, id: \.self) { unit in
                        Text(unit).tag(unit)
                    }
                }
                .pickerStyle(.menu)
                .labelsHidden()
            case .number(let suffix):
                TextField(label, text: $feedbackDraftValue)
                    .keyboardType(.decimalPad)
                    .textFieldStyle(.roundedBorder)
                if let suffix {
                    Text(suffix).font(.caption).foregroundStyle(theme.foregroundSoft)
                }
            case .text(let placeholder):
                TextField(placeholder.map(Self.feedbackText) ?? label, text: $feedbackDraftValue, axis: .vertical)
                    .lineLimit(1...3)
                    .textFieldStyle(.roundedBorder)
            }
        }
    }

    /// Everything the app currently believes about this ingredient, folded by default: what a person
    /// needs in front of them to know whether a value is wrong. Only what the row or the
    /// `GET /ingredients/{id}` fetch actually carries; nothing is filled in.
    @ViewBuilder
    private var feedbackCurrentData: some View {
        let t = Strings.active
        let detail = fetchedIngredientDetail
        feedbackDataRow(t.feedbackTechIngredient, row.ingredientId)
        feedbackDataRow(t.feedbackTechCooking, t.cookingMethod(row.cookingMethod))
        feedbackDataRow(t.feedbackTechMeasured, t.feedbackMeasuredState(row.measuredState))
        if let eat = t.feedbackEatability(raw: detail?.canEatRaw ?? row.canEatRaw, cooked: detail?.canEatCooked) {
            feedbackDataRow(t.feedbackTechEatability, eat)
        }
        feedbackDataRow(t.feedbackTechYields, feedbackYieldsText)
        feedbackDataRow(t.feedbackTechReferenceWeight, "\(roundHalfUp(portionWeight(row, factor: 1))) g")
        if let units = feedbackCurrentValue(for: .servingUnits) { feedbackDataRow(t.feedbackTechUnits, units) }
        if let group = feedbackCurrentValue(for: .foodGroup) { feedbackDataRow(t.feedbackTechFoodGroup, group) }
        if let nutrition = detail?.referenceNutrition {
            feedbackDataRow(t.feedbackTechPer100, feedbackNutritionText(nutrition))
        } else if detail == nil {
            Text(t.feedbackCurrentDataLoading).font(.caption).foregroundStyle(theme.foregroundSoft)
        }
    }

    private func feedbackDataRow(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.caption2).foregroundStyle(theme.foregroundSoft)
            Text(value).font(.caption).foregroundStyle(theme.foreground).textSelection(.enabled)
        }
    }

    /// "Grillé 75 % · Bouilli 110 %": every yield Knowledge holds, sorted, as cooked/raw percentages.
    private var feedbackYieldsText: String {
        let t = Strings.active
        guard !row.yieldFactors.isEmpty else { return t.feedbackTechYieldNone }
        return row.yieldFactors.sorted { $0.key < $1.key }
            .map { "\(t.cookingMethod($0.key)) \(Int(($0.value * 100).rounded())) %" }
            .joined(separator: " · ")
    }

    private func feedbackNutritionText(_ n: ReferenceNutrition) -> String {
        let t = Strings.active
        var parts: [String] = []
        if let v = n.energyKcal { parts.append(t.feedbackNutritionEnergy(String(Int(v.rounded())))) }
        if let v = n.proteinG { parts.append(t.feedbackNutritionProtein(formatNumber(v, lang: t.language))) }
        if let v = n.carbohydratesG { parts.append(t.feedbackNutritionCarbs(formatNumber(v, lang: t.language))) }
        if let v = n.fatG { parts.append(t.feedbackNutritionFat(formatNumber(v, lang: t.language))) }
        if let v = n.fiberG { parts.append(t.feedbackNutritionFiber(formatNumber(v, lang: t.language))) }
        return parts.joined(separator: " · ")
    }

    private func selectFeedbackError(category: String, error: FeedbackErrorDef) {
        expandedFeedbackDraft = (category, error)
        switch error.input {
        case .select(let options):
            feedbackDraftValue = options.first?.code ?? ""
            feedbackDraftUnit = ""
        case .numberUnit(let units):
            feedbackDraftValue = ""
            feedbackDraftUnit = units.first ?? ""
        case .number, .text:
            feedbackDraftValue = ""
            feedbackDraftUnit = ""
        }
    }

    private func addFeedbackCorrection() {
        guard let draft = expandedFeedbackDraft else { return }
        let value = feedbackDraftValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return }
        let unit: String?
        if case .numberUnit = draft.error.input {
            unit = feedbackDraftUnit
        } else {
            unit = nil
        }
        feedbackCorrections.append(
            FeedbackCorrection(category: draft.category, code: draft.error.code, value: value, unit: unit)
        )
        expandedFeedbackDraft = nil
        feedbackDraftValue = ""
        feedbackDraftUnit = ""
        if feedbackStatus.isError { feedbackStatus = .idle }
    }

    /// "Mesures & portions › Poids de référence : 180 g" — resolves the label back out of
    /// `FeedbackCatalog` by code, the same lookup `FeedbackDialog.tsx`'s `categoryLabel`/`errorLabel`
    /// do, rather than carrying the label alongside each pending correction.
    private func feedbackCorrectionSummary(_ correction: FeedbackCorrection) -> String {
        let category = FeedbackCatalog.categories.first { $0.code == correction.category }
        let error = category?.errors.first { $0.code == correction.code }
        var text = "\(category.map { Self.feedbackText($0.label) } ?? correction.category) › \(error.map { Self.feedbackText($0.label) } ?? correction.code)"
        if let value = correction.value {
            text = Strings.active.feedbackCorrection(field: text, value: value)
            if let unit = correction.unit { text += " \(unit)" }
        }
        return text
    }

    /// The ingredient's current value for a hinted error, shown next to it so the user can see what
    /// they would be contradicting — mirrors `FeedbackDialog.tsx`'s `currentValue()`. Only the fields
    /// this row actually carries: there is no result context here, unlike the sandbox, which also reads
    /// hints from a prediction result when the dialog opens from there instead of from the card.
    private func feedbackCurrentValue(for hint: FeedbackCurrentValueHint?) -> String? {
        guard let hint else { return nil }
        switch hint {
        case .referenceWeight:
            return "\(roundHalfUp(portionWeight(row, factor: 1))) g"
        case .displayUnit:
            return row.displayUnit
        case .servingUnits:
            return row.servingUnits.isEmpty ? Strings.active.feedbackNoUnits : row.servingUnits
                .map { pickLocalized($0.labels, preferring: LanguageSettings.shared.effective) ?? $0.unit }
                .joined(separator: ", ")
        case .rawCooked:
            return Strings.active.feedbackEatability(
                raw: fetchedIngredientDetail?.canEatRaw ?? row.canEatRaw, cooked: fetchedIngredientDetail?.canEatCooked)
        case .cookingMethod:
            return row.cookingMethod
        case .energy:
            guard let value = fetchedIngredientDetail?.referenceNutrition?.energyKcal else { return nil }
            return "\(Int(value.rounded())) kcal"
        case .protein:
            guard let value = fetchedIngredientDetail?.referenceNutrition?.proteinG else { return nil }
            return "\(formatNumber(value, lang: LanguageSettings.shared.effective)) g"
        case .fat:
            guard let value = fetchedIngredientDetail?.referenceNutrition?.fatG else { return nil }
            return "\(formatNumber(value, lang: LanguageSettings.shared.effective)) g"
        case .carbs:
            guard let value = fetchedIngredientDetail?.referenceNutrition?.carbohydratesG else { return nil }
            return "\(formatNumber(value, lang: LanguageSettings.shared.effective)) g"
        case .fiber:
            guard let value = fetchedIngredientDetail?.referenceNutrition?.fiberG else { return nil }
            return "\(formatNumber(value, lang: LanguageSettings.shared.effective)) g"
        case .nameFr:
            // A strict lookup, not `pickLocalized`: this hint asks specifically "what French name does
            // Knowledge have", and `pickLocalized`'s fallback would show the English name mislabelled
            // as French when only that one exists — the opposite of what the hint is asking.
            return fetchedIngredientDetail?.names.first { $0.lang == "fr" }?.text
        case .nameEn:
            return fetchedIngredientDetail?.names.first { $0.lang == "en" }?.text
        case .foodGroup:
            guard let code = fetchedIngredientDetail?.foodGroup else { return nil }
            return FeedbackCatalog.foodGroups.first { $0.code == code }.map { Self.feedbackText($0.label) } ?? code
        case .yieldFactor:
            guard row.cookingMethod != "raw", !row.yieldFactors.isEmpty else { return nil }
            let factor = resolveYieldFactor(row.yieldFactors, method: row.cookingMethod)
            return "\(Int((factor * 100).rounded())) %"
        }
    }

    private var canSendFeedback: Bool {
        let hasContent = !feedbackCorrections.isEmpty
            || !feedbackComment.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return hasContent && feedbackStatus != .sending && feedbackStatus != .done
    }

    private func submitFeedback() async {
        guard canSendFeedback else { return }
        feedbackStatus = .sending
        let trimmedComment = feedbackComment.trimmingCharacters(in: .whitespacesAndNewlines)
        let request = FeedbackRequest(
            name: row.label,
            ingredientId: row.ingredientId.isEmpty ? nil : row.ingredientId,
            corrections: feedbackCorrections,
            comment: trimmedComment.isEmpty ? nil : trimmedComment,
            cookingMethod: row.cookingMethod,
            measuredState: row.measuredState,
            source: nil
        )
        do {
            try await ReportSender.send(request)
            feedbackStatus = .done
        } catch let refusal as ReportRefusal {
            feedbackStatus = .error(refusal)
        } catch {
            feedbackStatus = .error(.unavailable)
        }
    }
}
