// SPDX-License-Identifier: MPL-2.0

import SwiftUI
import PocketNutritionCore

/// What a dictation or a photo recognised, on the add screen of its meal: "À vérifier" at the top, one row per food
/// the app is not sure of, then the foods it added by itself. The same for a capture made here and for one opened
/// from Aujourd'hui or the Journal.
///
/// A capture's foods belong to the meal it was made for: they are added to it, and listed while the screen shows
/// it. The capture is deleted once each of its foods is added or ignored.
extension MealBuilderView {

    // MARK: - Taking a result

    /// Looks a ready capture's foods up, once, and adds the ones the app is sure of.
    func takeCapture(_ localId: String) {
        guard !handledDictations.contains(localId), let entry = recognitionStore.entry(localId),
              let result = entry.result
        else { return }
        handledDictations.insert(localId)
        if entry.openItems.isEmpty && !result.items.isEmpty {
            recognition.delete(localId)
            return
        }
        Task { addSure(await review.open(entry, lang: LanguageSettings.shared.effective), of: entry) }
    }

    /// One action, into the capture's own meal, even if the screen shows another by now (the strip and its "Annuler"
    /// are then not shown). The food the person has opened or is replacing meanwhile is left to them.
    private func addSure(_ foods: [CaptureReview.Food], of entry: RecognitionEntry) {
        // Handled meanwhile, here or from another opening of the capture: not added a second time.
        let open = Set(recognitionStore.entry(entry.localId)?.openItems ?? [])
        let sure = foods.filter {
            open.contains($0.index) && $0.row != nil && $0.id != openReviewId && $0.id != replacing?.id
        }
        let meal = entry.filedMeal()
        guard !sure.isEmpty, let day = startOfLocalDay(meal.day),
              let patch = editor.add(
                sure.compactMap { $0.row?.asMealItem() }, to: meal.slot, on: day, at: entry.mealDate(),
                offersUndo: false)
        else { return }
        let ids = patch.upserts.flatMap(\.items).map(\.id)
        review.remember(zip(ids, sure).map { id, food in
            CaptureReview.Added(
                id: id, meal: meal, isPhoto: entry.isPhoto == true,
                usualQuantity: food.isUsualPortion ? food.row?.quantity : nil)
        })
        if meal == captureMeal {
            strip.added(ids)
            lastAddPatch = patch
            ticksBeforeLastAdd = (addedRecipeIds, appliedDishIds)
        }
        sure.forEach(finishReview)
    }

    /// The food was added or ignored.
    func finishReview(of food: CaptureReview.Food) {
        review.remove(food.id)
        if replacing?.id == food.id { stopReplacing() }
        if openReviewId == food.id { openReviewId = nil }
        recognitionStore.markHandled(food.index, of: food.captureId)
        if recognitionStore.entry(food.captureId)?.openItems.isEmpty == true { recognition.delete(food.captureId) }
    }

    /// "Chercher un autre aliment": the search opens on what was said, and what is added next takes its place.
    private func searchOther(for food: CaptureReview.Food) {
        replacing = food
        query = food.item.rawText
        isQueryFocused = true
    }

    func stopReplacing() {
        replacing = nil
        query = ""
        isQueryFocused = false
    }

    // MARK: - The section

    /// Whole while the search field is empty. While typing it shrinks to one line, so the results stay in view.
    @ViewBuilder
    var reviewContent: some View {
        if let replacing {
            replacingLine(replacing)
        } else if isTyping {
            if !waitingFoods.isEmpty { waitingLine }
        } else {
            if !waitingFoods.isEmpty || !emptyCaptures.isEmpty { waitingSection }
            addedSection
        }
    }

    /// The foods to check of the captures made for the meal on screen.
    private var waitingFoods: [CaptureReview.Food] {
        review.foods.filter { food in
            // Not one handled from another opening of the same capture.
            guard let entry = recognitionStore.entry(food.captureId) else { return false }
            return entry.filedMeal() == captureMeal && entry.openItems.contains(food.index)
        }
    }

    /// Captures of this meal in which no food was recognised.
    private var emptyCaptures: [RecognitionEntry] {
        handledDictations.compactMap(recognitionStore.entry).filter {
            $0.state == .ready && $0.result?.items.isEmpty == true && $0.filedMeal() == captureMeal
        }
        .sorted { $0.createdAt < $1.createdAt }
    }

    private var waitingSection: some View {
        AddSection(title: Strings.active.reviewTitle) {
            ForEach(Array(waitingFoods.enumerated()), id: \.element.id) { index, food in
                if index > 0 { Divider().overlay(PnColor.inkLine) }
                ReviewFoodRow(
                    food: food, isOpen: openReviewId == food.id, isWeightFocused: $isReviewWeightFocused,
                    actions: actions(for: food))
            }
            ForEach(emptyCaptures) { entry in
                emptyCaptureRow(entry)
            }
        }
        .accessibilityIdentifier("review-section")
    }

    private func actions(for food: CaptureReview.Food) -> ReviewFoodRow.Actions {
        let lang = LanguageSettings.shared.effective
        return .init(
            toggle: {
                isReviewWeightFocused = false
                openReviewId = openReviewId == food.id ? nil : food.id
            },
            edit: { review.edit(food.id, row: $0) },
            choose: { choice in Task { await review.choose(choice, for: food.id, lang: lang) } },
            retry: { Task { await review.resolve(food.id, lang: lang) } },
            searchOther: { searchOther(for: food) },
            ignore: { finishReview(of: food) },
            add: {
                isReviewWeightFocused = false
                put(food.rows, for: food)
            })
    }

    /// Nothing was recognised: what was heard, and the way to be done with it.
    private func emptyCaptureRow(_ entry: RecognitionEntry) -> some View {
        let t = Strings.active
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(t.voiceNoItems).font(.subheadline.weight(.medium)).foregroundStyle(PnColor.inkDefault)
                if let transcript = entry.result?.transcript, !transcript.isEmpty {
                    Text(t.reviewHeard(transcript)).font(.caption).foregroundStyle(PnColor.inkSoft)
                }
            }
            Spacer(minLength: 0)
            Button(t.reviewIgnore) { recognition.delete(entry.localId) }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(PnColor.brandLeafDeep)
                .frame(minHeight: 44)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }

    /// "À vérifier · 2" while typing: back to the section.
    private var waitingLine: some View {
        let t = Strings.active
        return Button {
            query = ""
            isQueryFocused = false
        } label: {
            HStack {
                Text("\(t.reviewTitle) · \(waitingFoods.count)")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(PnColor.inkDefault)
                Spacer(minLength: 0)
                Image(systemName: "chevron.up")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(PnColor.inkSoft)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 12)
            .frame(minHeight: 44)
            .background(PnColor.surfaceCream, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("review-line")
    }

    private func replacingLine(_ food: CaptureReview.Food) -> some View {
        let t = Strings.active
        return HStack(spacing: 12) {
            Text(t.reviewSearchingFor(food.item.rawText))
                .font(.footnote)
                .foregroundStyle(PnColor.inkDefault)
                .lineLimit(2)
            Spacer(minLength: 0)
            Button(t.searchCancel, action: stopReplacing)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(PnColor.brandLeafDeep)
                .frame(minHeight: 44)
        }
        .padding(.horizontal, 12)
        .background(PnColor.surfaceCream, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .accessibilityIdentifier("review-replacing")
    }

    // MARK: - Added by itself

    /// The foods added without asking that are still in this meal, as they are now: "225 g · bouilli · portion
    /// habituelle". A tap puts one in the slot bar's strip, for its quantity.
    @ViewBuilder
    private var addedSection: some View {
        let t = Strings.active
        let foods = slotFoods
        let shown = review.added.filter { $0.meal == captureMeal }.compactMap { added in
            foods.first { $0.recordId == added.id }.map { (added: added, item: $0) }
        }
        if let first = shown.first {
            AddSection(title: first.added.isPhoto ? t.reviewAddedPhoto : t.reviewAddedDictation) {
                ForEach(Array(shown.enumerated()), id: \.element.added.id) { index, food in
                    if index > 0 { Divider().overlay(PnColor.inkLine).padding(.leading, 70) }
                    AddRow(
                        thumbnail: .letter(food.item.label), title: food.item.label, detail: detail(food.item, food.added),
                        isAdded: true, onOpen: { openInStrip(food.added.id) }, onAdd: {})
                        .accessibilityIdentifier("review-added-\(food.item.label)")
                }
            }
        }
    }

    private func detail(_ item: MealItem, _ added: CaptureReview.Added) -> String {
        let t = Strings.active
        let text = t.journalFoodDetail(
            quantity: roundHalfUp(item.quantityG), unit: item.portion?.unit ?? "g", method: item.cookingMethod)
        return added.usualQuantity == item.quantityG ? "\(text) · \(t.reviewUsualPortion)" : text
    }

    private func openInStrip(_ recordId: String) {
        lastAddPatch = nil
        strip.added([recordId])
    }
}
