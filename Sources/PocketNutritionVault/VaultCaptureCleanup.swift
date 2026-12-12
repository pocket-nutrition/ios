// SPDX-License-Identifier: MPL-2.0

import Foundation
import PocketNutritionCore

/// What one cleanup pass did, as a delta for the caller's current state (a capture may be discarded while
/// the network calls run).
public struct CaptureCleanupResult: Equatable, Sendable {
    /// The state as the pass left it, built from the snapshot it was given.
    public var state: CaptureCleanupState
    /// Capture records now deleted on the server (or already gone).
    public var deleted: Set<String> = []
    public var failure: JournalSyncFailure?
}

/// Deletes the `capture` records that have served their purpose, with ordinary tombstones.
///
/// Reads the sync feed from its own cursor, which starts at 0 so records written before this version are
/// found too, and keeps track of the live capture records. Which ones go is `captureRecordsToDelete`'s rule.
public struct VaultCaptureCleanup: Sendable {

    private let session: VaultStoredSession
    private let server: any VaultServing

    public init(session: VaultStoredSession, server: any VaultServing) {
        self.session = session
        self.server = server
    }

    /// `state` must belong to this session's account. `awaitingImport` are the records this phone still
    /// waits to import (`captureRecordIdsAwaitingImport`).
    public func run(state: CaptureCleanupState, awaitingImport: Set<String>, now: Double) async -> CaptureCleanupResult {
        var result = CaptureCleanupResult(state: state)
        do {
            try await pull(&result.state)
            let doomed = captureRecordsToDelete(
                seen: result.state.seen, awaitingImport: awaitingImport, discarded: Set(result.state.discarded.keys),
                now: now)
            for id in doomed {
                guard let known = result.state.seen[id] else { continue }
                do {
                    try await server.deleteRecord(apiKey: session.apiKey, id: id, revision: known.revision + 1)
                } catch VaultError.outcome(.revisionConflict) {
                    continue  // written meanwhile: the next pass pulls its new revision and decides again
                } catch VaultError.outcome(.other(404)) {
                    // Already gone.
                }
                result.state.seen[id] = nil
                result.state.discarded[id] = nil
                result.deleted.insert(id)
            }
        } catch {
            result.failure = Self.classify(error)
        }
        result.state.pruneDiscarded(now: now)
        return result
    }

    private func pull(_ state: inout CaptureCleanupState) async throws {
        while true {
            let page = try await server.sync(apiKey: session.apiKey, since: state.cursor)
            for record in page.records where record.type == VaultProtocol.captureRecordType {
                state.absorb(
                    id: record.id, deleted: record.deleted,
                    record: CaptureRecordSeen(
                        revision: record.revision, isCollected: record.keyId == VaultProtocol.userKeyId,
                        updatedAt: record.updatedAt.flatMap(vaultTimestampSeconds)))
            }
            let before = state.cursor
            state.cursor = max(state.cursor, page.cursor)
            guard page.hasMore, state.cursor > before else { return }
        }
    }

    private static func classify(_ error: Error) -> JournalSyncFailure {
        switch error {
        case VaultError.offline: return .offline
        case VaultError.outcome(.unauthorized): return .unauthorized
        case VaultError.outcome(.quotaExceeded): return .quotaExceeded
        default: return .server
        }
    }
}

extension CaptureCleanupState {

    /// This state (the CURRENT one) with a pass folded in: the pass's view of the feed, and the discards made
    /// here while it ran.
    public func merging(_ result: CaptureCleanupResult, snapshot: CaptureCleanupState) -> CaptureCleanupState {
        var next = result.state
        for (id, at) in discarded where snapshot.discarded[id] == nil && !result.deleted.contains(id) {
            next.discarded[id] = at
        }
        return next
    }
}
