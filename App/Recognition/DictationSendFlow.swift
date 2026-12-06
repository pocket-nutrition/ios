// SPDX-License-Identifier: MPL-2.0

import Foundation
import Observation
import PocketNutritionCore

/// Cancel after stop (website#202): a stopped dictation waits 5 s behind "Dictée envoyée · Annuler" before it
/// is uploaded. The clip is already an entry on the phone (never lost), held by the coordinator; "Annuler"
/// deletes it, and the app leaving the front or the screen closing sends it at once. The rules are Core's
/// `DictationSendHold`; this only runs its clock and carries out its actions.
@MainActor
@Observable
final class DictationSendFlow {

    /// The add screen's snackbar for a dictation.
    struct Snackbar: Identifiable, Equatable {
        enum Kind: Equatable { case sent, erased }
        let id = UUID()
        let kind: Kind
    }

    private(set) var snackbar: Snackbar?
    private var rules = DictationSendHold()

    @ObservationIgnored private weak var coordinator: RecognitionCoordinator?
    /// Closes the 5 s window of the held clip.
    @ObservationIgnored private var holdTimer: Task<Void, Never>?
    /// Takes the snackbar down.
    @ObservationIgnored private var noticeTimer: Task<Void, Never>?

    /// How long "Dictée effacée" stays.
    private static let erasedNoticeSeconds: Double = 3

    /// The dictation waiting out its 5 s: no "analysing" banner for it yet.
    var heldId: String? { rules.held }

    /// A clip just saved as an entry: held from now, sent when the window closes.
    func hold(_ localId: String, coordinator: RecognitionCoordinator) {
        self.coordinator = coordinator
        coordinator.hold(localId)
        perform(rules.hold(localId, at: Self.now))
        show(.sent, for: DictationSendHold.windowSeconds)
        holdTimer?.cancel()
        holdTimer = Task { [weak self] in
            try? await Task.sleep(for: .seconds(DictationSendHold.windowSeconds))
            guard !Task.isCancelled, let self else { return }
            perform(rules.tick(at: Self.now))
        }
    }

    /// "Annuler" on "Dictée envoyée": the clip is deleted from the phone.
    func undo() {
        holdTimer?.cancel()
        perform(rules.undo())
        dismiss()
    }

    /// The app leaves the front or the screen closes: a waiting clip goes now.
    func flush() {
        holdTimer?.cancel()
        perform(rules.flush())
        if snackbar?.kind == .sent { dismiss() }
    }

    /// "Effacer" erased the recording: a plain notice, no undo.
    func showErased() {
        show(.erased, for: Self.erasedNoticeSeconds)
    }

    private func perform(_ actions: [DictationHoldAction]) {
        for action in actions {
            switch action {
            case .send(let localId): coordinator?.release(localId)
            case .erase(let localId): coordinator?.delete(localId)
            }
        }
    }

    private func show(_ kind: Snackbar.Kind, for seconds: Double) {
        noticeTimer?.cancel()
        snackbar = Snackbar(kind: kind)
        noticeTimer = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled else { return }
            self?.snackbar = nil
        }
    }

    private func dismiss() {
        noticeTimer?.cancel()
        snackbar = nil
    }

    private static var now: Double { ProcessInfo.processInfo.systemUptime }
}
