// SPDX-License-Identifier: MPL-2.0

import Testing

import PocketNutritionCore

/// Why a pending food waits, and when it is asked again (website#212). Android's `PendingOutcomeTest` and
/// `PendingRetryTest` run the same cases. The clock is a plain number, passed to each call.
@Suite("pending retry")
struct PendingRetryTests {

    // MARK: - Why it waits

    @Test("no connection is Hors ligne; a timeout, a refused host, a 5xx, 408, 429 or an unreadable answer is Serveur injoignable; another 4xx is unavailable",
          arguments: [
              (ApiError.offline, PendingOutcome.retry(.offline)),
              (.timedOut, .retry(.unreachable)),
              (.unreachable, .retry(.unreachable)),
              (.badStatus(500), .retry(.unreachable)),
              (.badStatus(502), .retry(.unreachable)),
              (.badStatus(503), .retry(.unreachable)),
              (.badStatus(504), .retry(.unreachable)),
              (.badStatus(408), .retry(.unreachable)),
              (.badStatus(429), .retry(.unreachable)),
              (.badStatus(400), .unavailable),
              (.badStatus(404), .unavailable),
              (.badStatus(422), .unavailable),
              (.malformedResponse, .retry(.unreachable)),
          ])
    func classification(failure: ApiError, expected: PendingOutcome) {
        #expect(pendingOutcome(of: failure) == expected)
    }

    // MARK: - When it is asked again

    @Test("starts idle: no countdown, nothing due")
    func startsIdle() {
        let retry = PendingRetry()
        #expect(retry.phase == .idle)
        #expect(retry.secondsLeft(now: 0) == nil)
        #expect(!retry.isDue(now: 1_000))
    }

    @Test("a failure outside an attempt schedules the next one 30 s later, and the line counts down to it")
    func failureSchedules() {
        var retry = PendingRetry()
        retry.failed(.offline, now: 100)
        #expect(retry.phase == .waiting(.offline, nextAttemptAt: 130))
        #expect(retry.secondsLeft(now: 100) == 30)
        #expect(retry.secondsLeft(now: 106) == 24)
        #expect(retry.secondsLeft(now: 129.2) == 1)
        #expect(retry.secondsLeft(now: 130) == 0)
        #expect(!retry.isDue(now: 129.9))
        #expect(retry.isDue(now: 130))
    }

    @Test("attempts never overlap")
    func noOverlap() {
        var retry = PendingRetry()
        let first = retry.begin()
        let second = retry.begin()
        #expect(first)
        #expect(!second)
        #expect(retry.phase == .attempting)
    }

    @Test("a successful attempt goes back to idle")
    func successIdles() {
        var retry = PendingRetry()
        retry.failed(.offline, now: 0)
        retry.beginAttempt()
        retry.end(now: 31)
        #expect(retry.phase == .idle)
    }

    @Test("a failed attempt waits 30 s from its end")
    func failedAttemptWaits() {
        var retry = PendingRetry()
        retry.beginAttempt()
        retry.failed(.unreachable, now: 5)
        retry.end(now: 12)
        #expect(retry.phase == .waiting(.unreachable, nextAttemptAt: 42))
    }

    @Test("within an attempt, Hors ligne wins over Serveur injoignable, in either order",
          arguments: [[PendingReason.unreachable, .offline], [.offline, .unreachable]])
    func offlineWins(order: [PendingReason]) {
        var retry = PendingRetry()
        retry.beginAttempt()
        retry.failed(order[0], now: 1)
        retry.failed(order[1], now: 2)
        retry.end(now: 3)
        #expect(retry.phase == .waiting(.offline, nextAttemptAt: 33))
    }

    @Test("a failure while waiting keeps the countdown and takes the newer reason")
    func failureWhileWaiting() {
        var retry = PendingRetry()
        retry.failed(.offline, now: 0)
        retry.failed(.unreachable, now: 10)
        #expect(retry.phase == .waiting(.unreachable, nextAttemptAt: 30))
    }

    @Test("Réessayer tries now and restarts the countdown")
    func retryNowRestarts() {
        var retry = PendingRetry()
        retry.failed(.offline, now: 0)
        retry.beginAttempt()
        #expect(retry.secondsLeft(now: 10) == nil)
        retry.failed(.offline, now: 11)
        retry.end(now: 11)
        #expect(retry.phase == .waiting(.offline, nextAttemptAt: 41))
    }

    @Test("nothing pending any more stops the countdown, not an attempt in flight")
    func cleared() {
        var waiting = PendingRetry()
        waiting.failed(.offline, now: 0)
        waiting.cleared()
        #expect(waiting.phase == .idle)

        var attempting = PendingRetry()
        attempting.beginAttempt()
        attempting.cleared()
        #expect(attempting.phase == .attempting)
    }

    @Test("an end without an attempt changes nothing")
    func endWithoutAttempt() {
        var retry = PendingRetry()
        retry.failed(.offline, now: 0)
        retry.end(now: 5)
        #expect(retry.phase == .waiting(.offline, nextAttemptAt: 30))
    }

    @Test("the countdown stays within 0…30 when the clock jumps")
    func clockJumps() {
        var retry = PendingRetry()
        retry.failed(.offline, now: 100)
        #expect(retry.secondsLeft(now: 90) == 30)
        #expect(retry.secondsLeft(now: 200) == 0)
    }
}

private extension PendingRetry {
    /// `begin()` where the test is about what follows: it must start an attempt.
    mutating func beginAttempt(sourceLocation: SourceLocation = #_sourceLocation) {
        let started = begin()
        #expect(started, sourceLocation: sourceLocation)
    }
}
