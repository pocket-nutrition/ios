// SPDX-License-Identifier: MPL-2.0

import Foundation
import Observation
import PocketNutritionCore

/// Nutriments affichés on this phone (meal-logging topic 1b, decision 11). One list: with daily targets on it
/// is the targets' watch list, kept in `TargetsStore` (and the vault); with targets off it is the person's own
/// list, kept here in `nutrients-shown.json` beside `targets.json`. The rules are Core's `NutrientsShown`.
@MainActor
@Observable
final class NutrientsShownStore {

    /// The own list (targets off), nil until the person changes it: the card then shows the three macros.
    private(set) var ownKeys: [String]?

    @ObservationIgnored private let file: NutrientsShownFile

    init(fileURL: URL? = nil) {
        if let fileURL {
            file = NutrientsShownFile(url: fileURL)
        } else {
            let directory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            file = NutrientsShownFile(url: directory.appendingPathComponent("nutrients-shown.json"))
        }
        ownKeys = file.load()
    }

    /// "Targets on" for this list: the preview flag, and targets set up.
    static func targetsOn(isEnabled: Bool, targets: TargetsStore) -> Bool { isEnabled && targets.hasTargets }

    func state(targets: TargetsStore, isTargetsEnabled: Bool) -> NutrientsShown {
        NutrientsShown(
            targetsOn: Self.targetsOn(isEnabled: isTargetsEnabled, targets: targets),
            watchKeys: targets.watchList.keys, ownKeys: ownKeys)
    }

    /// The nutrients the day card shows, in the person's order.
    func chosen(targets: TargetsStore, isTargetsEnabled: Bool) -> [String] {
        state(targets: targets, isTargetsEnabled: isTargetsEnabled).chosen
    }

    /// Writes a change where the list lives: the watch list with targets on, the own file with targets off.
    func apply(_ next: NutrientsShown, targets: TargetsStore) {
        if next.targetsOn {
            if next.watchKeys != targets.watchList.keys { targets.setWatchKeys(next.watchKeys) }
        } else if next.ownKeys != ownKeys, let keys = next.ownKeys {
            ownKeys = keys
            try? file.save(keys)
        }
    }
}
