// SPDX-License-Identifier: MPL-2.0

import Foundation
import Observation
import PocketNutritionCore
import PocketNutritionVault
import UIKit

/// The microphone side of dictating a meal from the add-ingredient screen: permission, recording, and
/// handing the clip to the recognition coordinator. Meal photos take the same path (one entry, one
/// ticket, the result added to the meal), only the capture differs.
///
/// Every recording becomes a local entry BEFORE any network call, so a dictation is never lost to a bad
/// connection; only "Effacer" (`erase`) throws a clip away before that. A stopped clip then waits 5 s behind
/// "Dictée envoyée · Annuler" (`sendFlow`) before it is uploaded. The entries made here are
/// remembered in `recordedIds` so the screen can follow them and add what they recognise to the meal.
@MainActor
@Observable
final class DictationSession {

    enum MicAlert: Identifiable {
        case explainer, denied
        var id: Self { self }
    }

    let recorder = VoiceRecorder()
    let sendFlow = DictationSendFlow()
    /// "Effacer" was tapped past 10 s: it asks once first. The recording goes on meanwhile.
    var isConfirmingErase = false
    var micAlert: MicAlert?
    var errorMessage: String?
    /// The microphone or the camera was tapped with no vault account: one sentence says why, with "Activer".
    var isExplainingVault = false
    /// "Activer" was chosen: the vault onboarding opens instead of recording.
    var isShowingVault = false
    /// The recognition server does not take this account's captures: `recognitionClosedBody`
    /// shows instead of recording or photographing.
    var isShowingClosed = false
    /// The access check of a tap is running: further taps on the microphone or the camera are ignored.
    private(set) var isCheckingAccess = false
    /// Entries recorded from this screen, oldest first.
    private(set) var recordedIds: [String] = []

    /// The meal the capture under way is for: the add screen's when its tile was tapped, whatever
    /// it shows by the time the capture is made.
    private var meal: CaptureMeal?
    private let authorizer: any MicrophoneAuthorizing
    private let checkAccess: @MainActor () async -> RecognitionAccess

    init(
        authorizer: any MicrophoneAuthorizing = AVFoundationMicrophoneAuthorizer(),
        checkAccess: @escaping @MainActor () async -> RecognitionAccess = RecognitionAccessGate.check
    ) {
        self.authorizer = authorizer
        self.checkAccess = checkAccess
    }

    /// Voice needs a linked vault account (that is where the result is delivered). Without one the mic
    /// explains so and offers the onboarding, never an upload.
    func tapMic(for meal: CaptureMeal, store: RecognitionEntryStore, coordinator: RecognitionCoordinator) {
        self.meal = meal
        guard requireVault() else { return }
        whenAllowed { [weak self] in
            guard let self else { return }
            switch authorizer.status() {
            case .granted: begin(store: store, coordinator: coordinator)
            case .undetermined: micAlert = .explainer
            case .denied: micAlert = .denied
            }
        }
    }

    /// Only reached from the explainer, i.e. when the OS dialog is guaranteed to appear.
    func requestMicrophone(store: RecognitionEntryStore, coordinator: RecognitionCoordinator) {
        Task {
            if await authorizer.requestAccess() {
                begin(store: store, coordinator: coordinator)
            } else {
                micAlert = .denied
            }
        }
    }

    /// "Arrêter et envoyer": the clip is kept, then sent once its 5 s "Annuler" is over.
    func stop(store: RecognitionEntryStore, coordinator: RecognitionCoordinator) {
        guard let url = recorder.stop() else { return }
        keep(url, store: store, coordinator: coordinator)
    }

    /// "Effacer": at once for a short recording, after one question from 10 s.
    func erase() {
        if DictationClock.erasingAsksFirst(elapsed: recorder.elapsed) {
            isConfirmingErase = true
        } else {
            eraseNow()
        }
    }

    /// Erases the recording: nothing was saved or sent. "Dictée effacée" says so.
    func eraseNow() {
        isConfirmingErase = false
        guard recorder.isRecording else { return }
        recorder.cancel()
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        sendFlow.showErased()
    }

    /// The screen closes or the app leaves the front: a recording stops and is kept, and a clip waiting out its
    /// 5 s is sent now, since nobody is left to tap "Annuler".
    func leave(store: RecognitionEntryStore, coordinator: RecognitionCoordinator) {
        if recorder.isRecording { stop(store: store, coordinator: coordinator) }
        sendFlow.flush()
    }

    // MARK: - Meal photo

    enum PhotoSource: Identifiable {
        case camera, library
        var id: Self { self }
    }

    /// The camera button was tapped for the first time: the explainer says where the photo goes, before
    /// any source is offered. The library needs no permission, so no system prompt would say it.
    var isExplainingPhoto = false
    /// The camera button was tapped: the source picker shows (camera or library).
    var isChoosingPhotoSource = false
    /// The camera was chosen. The library uses `isPickingFromLibrary` (a different presentation).
    var isTakingPhoto = false
    var isPickingFromLibrary = false

    /// Set once the photo explainer has been read and continued from: it is shown before the first photo
    /// only, like the microphone explainer before the first recording.
    private static let photoExplainedKey = "mealPhotoExplained"

    /// A photo is delivered through the vault like a dictation, so it needs the same linked account.
    func tapPhoto(for meal: CaptureMeal) {
        self.meal = meal
        guard requireVault() else { return }
        whenAllowed { [weak self] in
            guard let self else { return }
            guard UserDefaults.standard.bool(forKey: Self.photoExplainedKey) else {
                isExplainingPhoto = true
                return
            }
            isChoosingPhotoSource = true
        }
    }

    /// "Continue" on the photo explainer: it is not shown again, and the source picker follows.
    func continueFromPhotoExplainer() {
        UserDefaults.standard.set(true, forKey: Self.photoExplainedKey)
        isChoosingPhotoSource = true
    }

    /// The camera was refused in Settings: explain instead of opening a black viewfinder.
    var isCameraDenied = false

    func choose(_ source: PhotoSource, camera: any CameraAuthorizing = AVFoundationCameraAuthorizer()) {
        switch source {
        case .library:
            isPickingFromLibrary = true
        case .camera:
            switch camera.status() {
            // Not determined: the camera picker asks by itself.
            case .authorized, .notDetermined: isTakingPhoto = true
            default: isCameraDenied = true
            }
        }
    }

    /// Encodes the photo (metadata dropped, size bounded), saves it beside the clips and queues it like
    /// a dictation: persisted BEFORE any network call.
    func submitPhoto(_ image: UIImage, store: RecognitionEntryStore, coordinator: RecognitionCoordinator) {
        guard let jpeg = MealPhotoEncoder.jpeg(from: image),
              let url = try? store.savePhoto(jpeg),
              persist(url, store: store, coordinator: coordinator)
        else {
            errorMessage = Strings.active.photoSaveFailed
            return
        }
    }

    /// "Activer" in the explanation.
    func setUpVault() {
        isExplainingVault = false
        isShowingVault = true
    }

    // MARK: - Plumbing

    /// True when a capture may go ahead; otherwise the vault explanation shows.
    private func requireVault() -> Bool {
        switch captureTap(vaultLinked: VaultInbox.live() != nil) {
        case .capture: return true
        case .explainVault: isExplainingVault = true
        case .wait: break
        }
        return false
    }

    /// Asks the recognition server first, before any permission prompt, explainer or capture:
    /// a closed answer shows `recognitionClosedBody` instead. Taps during the check are ignored.
    private func whenAllowed(_ proceed: @escaping @MainActor () -> Void) {
        guard !isCheckingAccess else { return }
        isCheckingAccess = true
        Task { [weak self] in
            guard let self else { return }
            let access = await checkAccess()
            isCheckingAccess = false
            if access == .closed {
                isShowingClosed = true
            } else {
                proceed()
            }
        }
    }

    private func begin(store: RecognitionEntryStore, coordinator: RecognitionCoordinator) {
        recorder.onAutoStop = { [weak self] url in
            guard let self else { return }
            guard let url else {
                isConfirmingErase = false
                errorMessage = Strings.active.microphoneFailed
                return
            }
            keep(url, store: store, coordinator: coordinator)
        }
        do {
            try recorder.start(writingTo: store.newRecordingURL())
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        } catch {
            errorMessage = Strings.active.microphoneFailed
        }
    }

    /// A stopped clip (a tap, 60 s, an interruption): saved as an entry at once, held for its 5 s "Annuler".
    private func keep(_ url: URL, store: RecognitionEntryStore, coordinator: RecognitionCoordinator) {
        isConfirmingErase = false
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        guard let meal, let entry = try? store.createEntry(adopting: url, for: meal) else {
            errorMessage = Strings.active.voiceSaveFailed
            return
        }
        recordedIds.append(entry.localId)
        sendFlow.hold(entry.localId, coordinator: coordinator)
    }

    /// A photo is sent at once: it has no "Annuler" window.
    private func persist(_ url: URL, store: RecognitionEntryStore, coordinator: RecognitionCoordinator) -> Bool {
        guard let meal, let entry = try? store.createEntry(adopting: url, for: meal) else { return false }
        recordedIds.append(entry.localId)
        coordinator.track(entry.localId)
        return true
    }
}
