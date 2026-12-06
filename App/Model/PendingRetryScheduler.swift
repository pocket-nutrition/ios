// SPDX-License-Identifier: MPL-2.0

import Foundation
import Observation
import PocketNutritionCore

/// Runs Core's `PendingRetry` for the foods saved without their figures (website#212): an attempt asks every pending
/// record, one attempt at a time, and while the app is in front a failed one is followed by another 30 s later. The
/// retry line reads `schedule` and its "Réessayer" calls `retryNow()`. Nothing runs in the background: the timer
/// stops when the app leaves the front, and coming back tries at once.
@MainActor
@Observable
final class PendingRetryScheduler {
    /// Where the retries stand: no line, "calcul…", or why the foods wait and when the next attempt comes.
    private(set) var schedule = PendingRetry()

    /// Asks every pending record and returns when all of them are answered or failed. Set by `SlotFoodEditor`.
    @ObservationIgnored var attempt: () async -> Void = {}
    @ObservationIgnored private var timer: Task<Void, Never>?
    @ObservationIgnored private var isInFront = true
    @ObservationIgnored private let now: () -> Date

    init(now: @escaping () -> Date = Date.init) {
        self.now = now
    }

    /// Asks the pending records now, unless an attempt is already in flight: the app coming to the front, the
    /// network coming back, an answer that arrived, "Réessayer", and the timer.
    func retryNow() {
        guard schedule.begin() else { return }
        timer?.cancel()
        Task {
            await attempt()
            schedule.end(now: now().timeIntervalSince1970)
            armTimer()
        }
    }

    /// A request for a pending record failed for `reason`.
    func failed(_ reason: PendingReason) {
        schedule.failed(reason, now: now().timeIntervalSince1970)
        armTimer()
    }

    /// Nothing is pending any more.
    func cleared() {
        schedule.cleared()
        armTimer()
    }

    func enteredForeground() {
        isInFront = true
        retryNow()
    }

    func enteredBackground() {
        isInFront = false
        timer?.cancel()
        timer = nil
    }

    /// One timer at most, for the next attempt, and only while the app is in front.
    private func armTimer() {
        timer?.cancel()
        timer = nil
        guard isInFront, case .waiting(_, let next) = schedule.phase else { return }
        let delay = max(0, next - now().timeIntervalSince1970)
        timer = Task { [weak self] in
            try? await Task.sleep(for: .seconds(delay))
            guard !Task.isCancelled else { return }
            self?.retryNow()
        }
    }
}
