// SPDX-License-Identifier: MPL-2.0

import Foundation
import PocketNutritionCore
import UniformTypeIdentifiers

// The shared dish file in the app (meal-logging step 7): the `.pndishes` type, writing a file to share, and
// reading one into what the import sheet shows. The rules (check order, resolution, duplicates, export)
// are Core's `DishFile.swift`, tested against the contract's suites.

extension UTType {
    /// `org.pocketnutrition.dishes`, exported in Info.plist: extension `.pndishes`, media type
    /// `application/vnd.pocketnutrition.dishes+json`, conforming to JSON.
    static let pnDishes = UTType(exportedAs: "org.pocketnutrition.dishes", conformingTo: .json)
}

/// A file read and resolved, ready for the import sheet.
struct DishFilePreview: Identifiable {
    let id = UUID()
    let fileName: String
    let content: DishFileImport
}

enum DishFileTransfer {

    /// Writes every dish and starred food to "Mes plats 2026-12-03.pndishes" in a fresh temporary folder,
    /// for the share sheet. Nil if the file cannot be written.
    @MainActor
    static func writeExport(from store: MealShortcutsStore, now: Date = Date()) -> URL? {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("dish-export-\(UUID().uuidString)", isDirectory: true)
        let name = dishFileName(template: Strings.active.dishFileNameTemplate, date: now)
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let url = folder.appendingPathComponent(name)
            try store.exportFile(at: now).write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }

    /// The bytes of a file the person picked or opened with the app. Files from the picker, or opened in
    /// place, are security scoped; a copy in the app's Inbox is removed once read.
    static func read(_ url: URL) -> Data? {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let data = try? Data(contentsOf: url)
        if url.path.contains("/Documents/Inbox/") { try? FileManager.default.removeItem(at: url) }
        return data
    }

    /// Reads and checks the file, then asks the API whether each ingredient id is still in the catalogue
    /// (`GET /ingredients/{id}`, one request per id, in parallel). An id the API does not know falls back to
    /// its label; an id it could not be asked about (offline) is kept as written rather than guessed.
    @MainActor
    static func prepare(_ data: Data, fileName: String, store: MealShortcutsStore) async
        -> Result<DishFilePreview, DishFileRefusal>
    {
        let file: DishFile
        switch readDishFile(data) {
        case .failure(let reason): return .failure(reason)
        case .success(let read): file = read
        }
        let catalogue = await lookUp(dishFileIngredientIds(file), lang: LanguageSettings.shared.effective)
        let content = importDishFile(
            file, catalogue: catalogue, existingDishes: store.dishesForImport,
            existingFavouriteKeys: store.favourites.pinned)
        return .success(DishFilePreview(fileName: fileName, content: content))
    }

    /// id → the catalogue's name for each id the catalogue knows, or the id itself when it could not be
    /// asked (kept: never dropped on a network error).
    private static func lookUp(_ ids: [String], lang: String) async -> [String: String] {
        await withTaskGroup(of: (String, String?).self) { group in
            for id in ids {
                group.addTask {
                    do {
                        guard let detail = try await PocketNutritionApi.shared.ingredientDetail(id) else {
                            return (id, nil)
                        }
                        return (id, pickLocalized(detail.names, preferring: lang) ?? id)
                    } catch {
                        // Offline or failing: keep the id as written, never drop it on a guess.
                        return (id, id)
                    }
                }
            }
            var known: [String: String] = [:]
            for await (id, name) in group { if let name { known[id] = name } }
            return known
        }
    }
}
