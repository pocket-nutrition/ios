// SPDX-License-Identifier: MPL-2.0

import Foundation
import Observation
import PocketNutritionCore
import PocketNutritionVault
import UIKit

/// Where the sync bookkeeping lives: one small file next to the journal. Not a secret (meal ids and
/// revision numbers), and not in `UserDefaults` because it grows with the journal.
struct JournalSyncStateStore: Sendable {

    let fileURL: URL

    static var standard: JournalSyncStateStore {
        let directory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return JournalSyncStateStore(fileURL: directory.appendingPathComponent("journal.sync.json"))
    }

    func load() -> JournalSyncState? {
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        return try? JSONDecoder().decode(JournalSyncState.self, from: data)
    }

    func save(_ state: JournalSyncState) {
        guard let data = try? JSONEncoder().encode(state) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }

    func clear() { try? FileManager.default.removeItem(at: fileURL) }
}

/// The capture-record cleanup's bookkeeping: its own cursor, the live capture records, and the
/// captures discarded here whose record is still to be deleted. Record ids and revisions only.
struct CaptureCleanupStateStore: Sendable {

    let fileURL: URL

    static var standard: CaptureCleanupStateStore {
        let directory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return CaptureCleanupStateStore(fileURL: directory.appendingPathComponent("captures.cleanup.json"))
    }

    func load() -> CaptureCleanupState? {
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        return try? JSONDecoder().decode(CaptureCleanupState.self, from: data)
    }

    func save(_ state: CaptureCleanupState) {
        guard let data = try? JSONEncoder().encode(state) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }

    func clear() { try? FileManager.default.removeItem(at: fileURL) }
}

/// Keeps the journal and the linked vault account in step: uploads what is new or edited here, brings
/// down what changed elsewhere, and settles conflicts (see `JournalSync`).
///
/// Nothing here needs the person to act. With a linked account the whole journal goes up the first time,
/// whatever was on the phone before the account existed; without one the coordinator does nothing and the
/// journal stays local. A failed sync is simply tried again at the next change or the next time the app
/// comes to the front.
///
/// Each pass also deletes the vault's `capture` records that have served their purpose
/// (`VaultCaptureCleanup`): a capture's result is not kept once its foods are in the journal.
@MainActor
@Observable
final class JournalSyncCoordinator {

    enum Status: Equatable {
        /// No linked account: the journal is only on this phone.
        case off
        case idle
        case syncing
        case offline
        case full
        case failed
    }

    private(set) var status: Status = .off
    private(set) var lastSyncedAt: Date?

    @ObservationIgnored private let journal: JournalStore
    @ObservationIgnored private let stateStore: JournalSyncStateStore
    @ObservationIgnored private let loadSession: () -> VaultStoredSession?
    @ObservationIgnored private let makeServer: @Sendable (URL) -> any VaultServing

    @ObservationIgnored private var state: JournalSyncState?
    @ObservationIgnored private let captureStateStore: CaptureCleanupStateStore
    @ObservationIgnored private var captureState: CaptureCleanupState?
    /// The capture records this phone still waits to import, or nil while its captures are not reliably
    /// loaded: the cleanup then waits, since an empty list would make every record look unclaimed.
    @ObservationIgnored var captureRecordsAwaitingImport: @MainActor () -> Set<String>? = { nil }
    @ObservationIgnored private var isRunning = false
    @ObservationIgnored private var runAgain = false
    @ObservationIgnored private var pending: Task<Void, Never>?
    /// A change waits out the pause before its sync: `flush` sends it at once when the app leaves.
    @ObservationIgnored private var isChangeWaiting = false
    @ObservationIgnored private var backgroundTask = UIBackgroundTaskIdentifier.invalid

    /// The pause after a change. Every add, edit and delete is saved at once, so a burst of them
    /// costs one sync, and a delete undone within the snackbar's 5 s costs none.
    static let changePause: Duration = .seconds(10)

    init(
        journal: JournalStore,
        stateStore: JournalSyncStateStore = .standard,
        captureStateStore: CaptureCleanupStateStore = .standard,
        loadSession: @escaping () -> VaultStoredSession? = {
            VaultSessionStore(secrets: KeychainSecretStore.vaultSession).load()
        },
        makeServer: @escaping @Sendable (URL) -> any VaultServing = { VaultClient(baseURL: $0) }
    ) {
        self.journal = journal
        self.stateStore = stateStore
        self.loadSession = loadSession
        self.makeServer = makeServer
        state = stateStore.load()
        self.captureStateStore = captureStateStore
        captureState = captureStateStore.load()
        journal.onChange = { [weak self] change in self?.noteChange(change) }
    }

    // MARK: - Triggers

    /// After a change, a pause first (`changePause`): changes come in bursts.
    func syncSoon(after delay: Duration = changePause) {
        pending?.cancel()
        pending = Task { [weak self] in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled else { return }
            await self?.syncNow()
        }
    }

    /// The app goes to the background: a change still waiting out its pause goes up now, under a background
    /// task so the system lets the sync finish.
    func flush() {
        guard isChangeWaiting else { return }
        pending?.cancel()
        endBackgroundTask()
        backgroundTask = UIApplication.shared.beginBackgroundTask(withName: "journal-sync") { [weak self] in
            self?.endBackgroundTask()
        }
        Task {
            await syncNow()
            endBackgroundTask()
        }
    }

    private func endBackgroundTask() {
        guard backgroundTask != .invalid else { return }
        UIApplication.shared.endBackgroundTask(backgroundTask)
        backgroundTask = .invalid
    }

    /// This phone is no longer linked (logged out, or the account was erased): forget the bookkeeping, keep
    /// every meal. A later account, or the same one again, starts from a full upload.
    func unlinked() {
        pending?.cancel()
        state = nil
        stateStore.clear()
        captureState = nil
        captureStateStore.clear()
        status = .off
    }

    /// A capture was imported, deleted or dismissed here: its vault record goes on the next sync, which is
    /// the usual one after a change. Remembered on disk until then, offline included.
    func discardCapture(recordId: String) {
        guard let session = loadSession() else { return }
        var current = boundCaptureState(to: session)
        current.discard(recordId, at: Date().timeIntervalSince1970)
        storeCapture(current)
        isChangeWaiting = true
        syncSoon()
    }

    func syncNow() async {
        guard !isRunning else {
            runAgain = true
            return
        }
        guard let session = loadSession() else {
            if state != nil { unlinked() }
            status = .off
            return
        }
        isRunning = true
        isChangeWaiting = false
        status = .syncing
        defer { isRunning = false }
        repeat {
            runAgain = false
            await runOnce(session)
        } while runAgain
    }

    // MARK: - One pass

    private func noteChange(_ change: JournalChange) {
        guard let session = loadSession() else { return }
        var current = boundState(to: session)
        switch change {
        case .saved(let id): current.markChanged(id.uuidString.lowercased())
        case .deleted(let id): current.markDeleted(id.uuidString.lowercased())
        }
        store(current)
        isChangeWaiting = true
        syncSoon()
    }

    private func runOnce(_ session: VaultStoredSession) async {
        let snapshot = boundState(to: session)
        if state != snapshot { store(snapshot) }
        let local = journal.meals.map(\.record)
        let result = await JournalSync(session: session, server: makeServer(session.serverURL))
            .run(local: local, state: snapshot)
        merge(result)
        switch result.failure {
        case nil:
            status = .idle
            lastSyncedAt = Date()
        case .offline: status = .offline
        case .quotaExceeded: status = .full
        case .unauthorized, .server: status = .failed
        }
        // Offline or unlinked, the cleanup could not reach the vault either; a full or failing server may still
        // take a deletion, which frees space (same rule as Android).
        if result.failure != .offline, result.failure != .unauthorized { await cleanUpCaptures(session) }
    }

    /// Deletes the capture records that have served their purpose. Its own failures change nothing visible:
    /// what is left is tried again on the next pass.
    private func cleanUpCaptures(_ session: VaultStoredSession) async {
        guard let awaiting = captureRecordsAwaitingImport() else { return }
        let snapshot = boundCaptureState(to: session)
        let result = await VaultCaptureCleanup(session: session, server: makeServer(session.serverURL))
            .run(state: snapshot, awaitingImport: awaiting, now: Date().timeIntervalSince1970)
        guard let current = captureState, current.accountId == session.accountId else {
            storeCapture(result.state)
            return
        }
        storeCapture(current.merging(result, snapshot: snapshot))
    }

    private func boundCaptureState(to session: VaultStoredSession) -> CaptureCleanupState {
        if let captureState, captureState.accountId == session.accountId { return captureState }
        return CaptureCleanupState(accountId: session.accountId)
    }

    private func storeCapture(_ new: CaptureCleanupState) {
        captureState = new
        captureStateStore.save(new)
    }

    /// Applies a result to the journal and to the *current* state, which may have moved on while the network
    /// calls ran: a meal edited meanwhile stays marked as changed, and is not overwritten by an older copy.
    private func merge(_ result: JournalSyncResult) {
        guard let current = state else { return }

        let edited = Dictionary(uniqueKeysWithValues: journal.meals.map { ($0.recordId, $0.modifiedAt.timeIntervalSince1970) })
        let applicable = result.applicableUpserts(localUpdatedAt: edited)
        journal.apply(
            upserts: applicable.compactMap { SavedMeal(record: $0) },
            deletes: Set(result.deletes.compactMap { UUID(uuidString: $0) }))
        store(current.merging(result, applied: applicable, localUpdatedAt: edited))
    }

    /// The state for this account: the saved one, or an empty one when none exists or it belongs to
    /// another account (which then gets the whole journal).
    private func boundState(to session: VaultStoredSession) -> JournalSyncState {
        if let state, state.accountId == session.accountId { return state }
        return JournalSyncState(accountId: session.accountId)
    }

    private func store(_ new: JournalSyncState) {
        state = new
        stateStore.save(new)
    }
}
