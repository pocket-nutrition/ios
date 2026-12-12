// SPDX-License-Identifier: MPL-2.0

import Foundation
import Testing

import PocketNutritionCore
@testable import PocketNutritionVault

private let now = 1_796_510_506.0  // 2026-12-05T22:41:46Z
private let fresh = "2026-12-05T22:00:00.000000Z"
private let old = "2026-11-20T08:00:00.000000Z"

@Suite("capture record cleanup against a vault")
struct CaptureCleanupTests {

    private let vault = MealsVault()
    private let session: VaultStoredSession

    init() throws {
        let crypto = VaultCrypto()
        let inbox = try crypto.newInboxKeyPair()
        session = VaultStoredSession(
            serverURL: URL(string: "https://vault.example")!, username: "alice", accountId: "acc-1",
            apiKey: "device-key", keyId: "kid", kdf: try crypto.newKdf(), userKey: try crypto.newKey(),
            inboxPublicKey: inbox.publicKey, inboxSecretKey: inbox.secretKey)
    }

    private var cleanup: VaultCaptureCleanup { VaultCaptureCleanup(session: session, server: vault) }

    private func collected(_ id: String, at updatedAt: String = fresh) {
        vault.store(id: id, type: "capture", revision: 2, keyId: "user", ciphertext: "c", updatedAt: updatedAt)
    }

    private func sealed(_ id: String, at updatedAt: String = fresh) {
        vault.store(id: id, type: "capture", revision: 1, keyId: "inbox", ciphertext: "s", updatedAt: updatedAt)
    }

    private func isTombstone(_ id: String) -> Bool { vault.records[id]?.deleted == true }

    @Test("the first pass reads from the start and deletes collected records, leaving meals alone")
    func firstPassDeletesCollected() async {
        vault.store(id: "meal-1", revision: 1, ciphertext: "m")
        collected("c1")
        collected("c2")
        let result = await cleanup.run(state: CaptureCleanupState(accountId: "acc-1"), awaitingImport: [], now: now)

        #expect(result.failure == nil)
        #expect(result.deleted == ["c1", "c2"])
        #expect(isTombstone("c1") && isTombstone("c2"))
        #expect(vault.records["c1"]?.revision == 3)
        #expect(vault.records["meal-1"]?.deleted == false)
        #expect(result.state.seen.isEmpty)
    }

    @Test("a record still awaiting import is kept, and goes on a later pass once it no longer is")
    func awaitingKept() async {
        collected("c1")
        let first = await cleanup.run(state: CaptureCleanupState(accountId: "acc-1"), awaitingImport: ["c1"], now: now)
        #expect(first.deleted.isEmpty)
        #expect(!isTombstone("c1"))
        #expect(first.state.seen["c1"]?.isCollected == true)

        let second = await cleanup.run(state: first.state, awaitingImport: [], now: now)
        #expect(second.deleted == ["c1"])
        #expect(isTombstone("c1"))
    }

    @Test("a sealed record is kept while fresh, deleted once discarded here or past the window")
    func sealedRecords() async {
        sealed("fresh")
        sealed("stale", at: old)
        sealed("mine")
        var state = CaptureCleanupState(accountId: "acc-1")
        state.discard("mine", at: now)
        let result = await cleanup.run(state: state, awaitingImport: [], now: now)

        #expect(result.deleted == ["mine", "stale"])
        #expect(!isTombstone("fresh"))
        #expect(result.state.discarded.isEmpty)
    }

    @Test("offline, the discard waits in the state and goes on the next pass")
    func offlineKeepsDiscard() async {
        sealed("mine")
        var state = CaptureCleanupState(accountId: "acc-1")
        state.discard("mine", at: now)
        vault.offline = true
        let offline = await cleanup.run(state: state, awaitingImport: [], now: now)
        #expect(offline.failure == .offline)
        #expect(offline.state.discarded["mine"] == now)

        vault.offline = false
        let online = await cleanup.run(state: offline.state, awaitingImport: [], now: now)
        #expect(online.deleted == ["mine"])
        #expect(isTombstone("mine"))
    }

    @Test("a record written meanwhile is not deleted blind: the next pass reads its new revision first")
    func conflictWaitsForNextPass() async {
        collected("c1")
        vault.beforeDelete = { [vault] in
            vault.store(id: "c1", type: "capture", revision: 3, keyId: "user", ciphertext: "c", updatedAt: fresh)
        }
        let first = await cleanup.run(state: CaptureCleanupState(accountId: "acc-1"), awaitingImport: [], now: now)
        #expect(first.deleted.isEmpty)
        #expect(!isTombstone("c1"))

        let second = await cleanup.run(state: first.state, awaitingImport: [], now: now)
        #expect(second.deleted == ["c1"])
        #expect(vault.records["c1"]?.revision == 4)
    }

    @Test("a record already gone on the server counts as deleted")
    func goneCountsAsDeleted() async {
        var state = CaptureCleanupState(accountId: "acc-1", cursor: 99)
        state.absorb(id: "ghost", deleted: false, record: CaptureRecordSeen(revision: 1, isCollected: true, updatedAt: now))
        let result = await cleanup.run(state: state, awaitingImport: [], now: now)
        #expect(result.failure == nil)
        #expect(result.deleted == ["ghost"])
        #expect(result.state.seen.isEmpty)
    }

    @Test("a tombstone from another phone forgets the record")
    func remoteTombstone() async {
        collected("c1")
        let first = await cleanup.run(state: CaptureCleanupState(accountId: "acc-1"), awaitingImport: ["c1"], now: now)
        vault.store(id: "c1", type: "capture", revision: 3, ciphertext: "", deleted: true)
        let second = await cleanup.run(state: first.state, awaitingImport: ["c1"], now: now)
        #expect(second.state.seen.isEmpty)
        #expect(second.deleted.isEmpty)
    }

    @Test("merging keeps discards made while the pass ran, and drops the ones it delivered")
    func mergeKeepsNewDiscards() {
        var snapshot = CaptureCleanupState(accountId: "acc-1")
        snapshot.discard("a", at: now)
        var current = snapshot
        current.discard("b", at: now + 1)
        var after = snapshot
        after.cursor = 7
        after.discarded["a"] = nil
        let merged = current.merging(CaptureCleanupResult(state: after, deleted: ["a"]), snapshot: snapshot)
        #expect(merged.cursor == 7)
        #expect(merged.discarded == ["b": now + 1])
    }
}
