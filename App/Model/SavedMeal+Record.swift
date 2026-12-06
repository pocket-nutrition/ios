// SPDX-License-Identifier: MPL-2.0

import Foundation
import PocketNutritionCore

/// The journal's meals as vault records, and back. The record's id is the meal's id, lowercased.
extension SavedMeal {

    var recordId: String { id.uuidString.lowercased() }

    var record: MealRecordPayload {
        MealRecordPayload(
            id: recordId,
            savedAt: savedAt.timeIntervalSince1970,
            updatedAt: modifiedAt.timeIntervalSince1970,
            items: items.map(\.record),
            totals: .init(
                energyKcal: totals.energyKcal, proteinG: totals.proteinG,
                carbohydratesG: totals.carbohydratesG, fatG: totals.fatG),
            slot: effectiveSlot.rawValue,
            nutrients: nutrients,
            pending: pending)
    }

    /// Nil when the record's ids are not UUIDs: not something this app wrote, so not something to show.
    init?(record: MealRecordPayload) {
        guard let id = UUID(uuidString: record.id) else { return nil }
        var items: [MealItem] = []
        for item in record.items {
            guard let itemId = UUID(uuidString: item.id) else { return nil }
            items.append(
                MealItem(
                    id: itemId, ingredientId: item.ingredientId, label: item.label, quantityG: item.quantityG,
                    cookingMethod: item.cookingMethod, measuredState: item.measuredState,
                    energyKcal: item.energyKcal, available: item.available, portion: item.portion,
                    macros: item.macros.map {
                        Macros(
                            energyKcal: $0.energyKcal, proteinG: $0.proteinG, carbohydratesG: $0.carbohydratesG,
                            fatG: $0.fatG)
                    }))
        }
        self.init(
            id: id, savedAt: Date(timeIntervalSince1970: record.savedAt), items: items,
            totals: Macros(
                energyKcal: record.totals.energyKcal, proteinG: record.totals.proteinG,
                carbohydratesG: record.totals.carbohydratesG, fatG: record.totals.fatG),
            updatedAt: Date(timeIntervalSince1970: record.updatedAt),
            slot: record.slot.flatMap(MealSlot.init(rawValue:)),
            nutrients: record.nutrients,
            pending: record.pending)
    }
}

extension MealItem {

    /// The record's id for this food, as `SavedMeal.record` writes it.
    var recordId: String { id.uuidString.lowercased() }

    /// One item of the meal's vault record.
    var record: MealRecordPayload.Item {
        .init(
            id: recordId, ingredientId: ingredientId, label: label, quantityG: quantityG,
            cookingMethod: cookingMethod, measuredState: measuredState, energyKcal: energyKcal,
            available: available, portion: portion,
            macros: macros.map {
                .init(
                    energyKcal: $0.energyKcal, proteinG: $0.proteinG, carbohydratesG: $0.carbohydratesG, fatG: $0.fatG)
            })
    }
}
