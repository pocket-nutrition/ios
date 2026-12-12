// SPDX-License-Identifier: MPL-2.0

import Foundation
import Testing

import PocketNutritionCore

// Same cases as Android's CaptureRecordCleanupTest.

private let window = StoredEntries.readyRetentionSeconds
private let now = 10_000_000.0

private func sealed(at updatedAt: Double? = now) -> CaptureRecordSeen {
    CaptureRecordSeen(revision: 1, isCollected: false, updatedAt: updatedAt)
}

private func collected(at updatedAt: Double? = now) -> CaptureRecordSeen {
    CaptureRecordSeen(revision: 2, isCollected: true, updatedAt: updatedAt)
}

private func entry(_ localId: String, _ state: RecognitionEntryState, record: String?) -> RecognitionEntry {
    var e = RecognitionEntry(localId: localId, createdAt: now, audioFile: nil)
    e.state = state
    e.vaultRecordId = record
    return e
}

private func toDelete(
    _ seen: [String: CaptureRecordSeen], awaiting: Set<String> = [], discarded: Set<String> = []
) -> [String] {
    captureRecordsToDelete(seen: seen, awaitingImport: awaiting, discarded: discarded, now: now, window: window)
}

@Suite("capture record cleanup")
struct CaptureRecordCleanupTests {

    @Test("the window is the local capture window, 7 days")
    func windowIsSevenDays() {
        #expect(window == 7 * 24 * 3600)
    }

    @Test("a collected record nobody here waits for is deleted")
    func collectedIsDeleted() {
        #expect(toDelete(["r1": collected()]) == ["r1"])
    }

    @Test("a record whose result is still to be imported is kept, collected or not")
    func awaitingIsKept() {
        #expect(toDelete(["r1": collected(), "r2": sealed()], awaiting: ["r1", "r2"]).isEmpty)
    }

    @Test("a record awaiting import is kept even past the window, and even if discarded")
    func awaitingWinsOverAgeAndDiscard() {
        let old = now - window - 1
        #expect(toDelete(["r1": collected(at: old), "r2": sealed(at: old)], awaiting: ["r1", "r2"], discarded: ["r1"]).isEmpty)
    }

    @Test("a sealed record unknown here and younger than the window is kept")
    func freshSealedIsKept() {
        #expect(toDelete(["r1": sealed(at: now - window)]).isEmpty)
    }

    @Test("a sealed record older than the window is deleted")
    func oldSealedIsDeleted() {
        #expect(toDelete(["r1": sealed(at: now - window - 1)]) == ["r1"])
    }

    @Test("a sealed record with no timestamp is kept")
    func undatedSealedIsKept() {
        #expect(toDelete(["r1": sealed(at: nil)]).isEmpty)
    }

    @Test("a record whose capture was discarded here is deleted, even still sealed and fresh")
    func discardedIsDeleted() {
        #expect(toDelete(["r1": sealed()], discarded: ["r1"]) == ["r1"])
    }

    @Test("the ids come out sorted")
    func sorted() {
        #expect(toDelete(["c": collected(), "a": collected(), "b": sealed()], discarded: ["b"]) == ["a", "b", "c"])
    }

    @Test("processing and ready entries await import; the others and entries with no record do not")
    func awaitingImport() {
        let entries = [
            entry("1", .processing, record: "r-processing"),
            entry("2", .ready, record: "r-ready"),
            entry("3", .needsRetry, record: "r-retry"),
            entry("4", .unrecoverable, record: "r-ended"),
            entry("5", .pendingUpload, record: "r-pending"),
            entry("6", .ready, record: nil),
        ]
        #expect(captureRecordIdsAwaitingImport(entries) == ["r-processing", "r-ready"])
    }
}

@Suite("capture cleanup state")
struct CaptureCleanupStateTests {

    @Test("a live record is remembered with its latest revision")
    func absorbLive() {
        var state = CaptureCleanupState(accountId: "acc")
        state.absorb(id: "r1", deleted: false, record: sealed())
        state.absorb(id: "r1", deleted: false, record: collected())
        #expect(state.seen == ["r1": collected()])
    }

    @Test("a tombstone forgets the record and its discard")
    func absorbTombstone() {
        var state = CaptureCleanupState(accountId: "acc", seen: ["r1": sealed()], discarded: ["r1": now])
        state.absorb(id: "r1", deleted: true, record: CaptureRecordSeen(revision: 2, isCollected: false, updatedAt: now))
        #expect(state.seen.isEmpty)
        #expect(state.discarded.isEmpty)
    }

    @Test("a discard keeps its first time")
    func discardKeepsFirstTime() {
        var state = CaptureCleanupState(accountId: "acc")
        state.discard("r1", at: now)
        state.discard("r1", at: now + 50)
        #expect(state.discarded == ["r1": now])
    }

    @Test("a discard whose record never showed up is forgotten after the window, not before")
    func pruneDiscarded() {
        var state = CaptureCleanupState(
            accountId: "acc", seen: ["seen-old": sealed()],
            discarded: ["unseen-old": now - window - 1, "unseen-edge": now - window, "seen-old": now - window - 1])
        state.pruneDiscarded(now: now, window: window)
        #expect(state.discarded == ["unseen-edge": now - window, "seen-old": now - window - 1])
    }
}

@Suite("vault timestamps")
struct VaultTimestampTests {

    @Test("UTC with microseconds, Z")
    func microsecondsZ() {
        #expect(vaultTimestampSeconds("2026-12-05T22:41:46.123456Z") == 1_796_510_506)
    }

    @Test("UTC with an explicit offset, and without fractions")
    func offsets() {
        #expect(vaultTimestampSeconds("2026-12-05T22:41:46+00:00") == 1_796_510_506)
        #expect(vaultTimestampSeconds("2026-12-05T23:41:46.5+01:00") == 1_796_510_506)
        #expect(vaultTimestampSeconds("2026-12-05T22:41:46Z") == 1_796_510_506)
    }

    @Test("anything else is nil")
    func garbage() {
        #expect(vaultTimestampSeconds("") == nil)
        #expect(vaultTimestampSeconds("2026-12-05") == nil)
        #expect(vaultTimestampSeconds("2026-12-05T22:41:46") == nil)
        #expect(vaultTimestampSeconds("yesterday at noon, roughly") == nil)
    }
}
