// SPDX-License-Identifier: MPL-2.0

import Foundation

// When pending foods are asked again (website#212): every 30 s while the app is in front, one attempt at a time.
// Android has the same rules with the same test cases (`PendingRetry.kt`, `PendingRetryTest`).

/// The retry schedule of the foods saved without their figures. Pure: the caller passes the time and runs the
/// requests. An attempt asks every pending record; a failure seen by any request (an attempt's, or the one that
/// follows an add or an edit) schedules the next attempt 30 s later, and the line counts down to it.
public struct PendingRetry: Equatable, Sendable {
    /// The pause between two attempts, in seconds.
    public static let interval: Double = 30

    public enum Phase: Equatable, Sendable {
        /// Nothing failed, or nothing is pending any more: no line.
        case idle
        /// The pending records are being asked: "calcul…".
        case attempting
        /// The last request failed for `reason`; the next attempt is due at `nextAttemptAt`.
        case waiting(PendingReason, nextAttemptAt: Double)
    }

    public private(set) var phase: Phase = .idle
    /// Why a request of the attempt in flight failed, if one did.
    private var attemptFailure: PendingReason?

    public init() {}

    /// Starts an attempt: true when the caller must ask the pending records now, false while one is in flight
    /// (a timer, "Réessayer" and the network coming back never overlap).
    public mutating func begin() -> Bool {
        guard phase != .attempting else { return false }
        phase = .attempting
        attemptFailure = nil
        return true
    }

    /// A request failed at `now`. During an attempt, "Hors ligne" wins over "Serveur injoignable": its requests
    /// run together, and one that found no connection says more. While waiting, the newer reason replaces the
    /// old one and the countdown goes on. Otherwise the next attempt is 30 s away.
    public mutating func failed(_ reason: PendingReason, now: Double) {
        switch phase {
        case .attempting:
            attemptFailure = attemptFailure == .offline ? .offline : reason
        case .waiting(_, let next):
            phase = .waiting(reason, nextAttemptAt: next)
        case .idle:
            phase = .waiting(reason, nextAttemptAt: now + Self.interval)
        }
    }

    /// The attempt's requests are all over: the next one 30 s from now if one failed, else nothing more.
    public mutating func end(now: Double) {
        guard phase == .attempting else { return }
        phase = attemptFailure.map { .waiting($0, nextAttemptAt: now + Self.interval) } ?? .idle
        attemptFailure = nil
    }

    /// Nothing is pending any more (computed, deleted, undone): the countdown stops. An attempt in flight ends
    /// on its own.
    public mutating func cleared() {
        if case .waiting = phase { phase = .idle }
    }

    /// Whether the next attempt is due at `now`.
    public func isDue(now: Double) -> Bool {
        guard case .waiting(_, let next) = phase else { return false }
        return now >= next
    }

    /// The whole seconds the line shows before the next attempt, rounded up and kept within 0…30 when the clock
    /// jumps. Nil unless waiting.
    public func secondsLeft(now: Double) -> Int? {
        guard case .waiting(_, let next) = phase else { return nil }
        return Int(min(Self.interval, max(0, ceil(next - now))))
    }
}
