// SPDX-License-Identifier: MPL-2.0

import PhotosUI
import SwiftUI
import PocketNutritionCore
import PocketNutritionVault

/// The add screen's captures: the three tiles (Code-barres · Photo · Dicter) with the vault's honest state, the
/// dictation panel and its snackbars, and what a dictation or a photo does once it is sent. Dicter is the only
/// way to dictate: the search field has no microphone.
extension MealBuilderView {

    // MARK: - Tiles

    /// Visible while the field is empty. Barcode works without a vault; Photo and Dicter wear a lock until
    /// one is linked, and a line under the tiles says why, with "Activer" (meal-logging topic 3). Once unlocked,
    /// the recognition server's latest unseen message shows under the tiles (`ServerNoticeCard`).
    var captureTiles: some View {
        let t = Strings.active
        // Dish mode keeps the barcode only (`AddScreenMode.showsCaptureTiles`): photo and dictation file a
        // meal capture in the journal.
        let showsCaptures = mode.showsCaptureTiles
        let locked = showsCaptures && showsCaptureVaultLock(vaultLinked: isVaultLinked)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                tile(t.addScreenTileBarcode, systemImage: "barcode.viewfinder", locked: false, compact: !showsCaptures) {
                    isQueryFocused = false
                    isScanningBarcode = true
                }
                if showsCaptures {
                    tile(t.addScreenTilePhoto, systemImage: "camera", locked: locked) {
                        isQueryFocused = false
                        dictation.tapPhoto(for: captureMeal)
                    }
                    tile(t.addScreenTileDictate, systemImage: "mic", locked: locked) {
                        isQueryFocused = false
                        dictation.tapMic(for: captureMeal, store: recognitionStore, coordinator: recognition)
                    }
                }
            }
            if locked {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(t.addScreenVaultLine)
                        .font(.caption)
                        .foregroundStyle(PnColor.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 4)
                    Button(t.addScreenVaultActivate) { dictation.isShowingVault = true }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(PnColor.brandLeafDeep)
                }
                .padding(.horizontal, 4)
            } else if showsCaptures, isVaultLinked == true, let shown = ServerNoticeStore.shared.noticeToShow {
                // Unlocked: the recognition server's own latest message, if it has one this phone has not
                // dismissed. Nothing otherwise, and nothing while recognition is locked.
                ServerNoticeCard(notice: shown.notice, host: shown.host) {
                    ServerNoticeStore.shared.dismiss(shown.notice)
                }
                .id(shown.notice.id)
            }
        }
    }

    /// `compact`: the barcode alone (dish mode), as one short row rather than a tall tile.
    private func tile(
        _ title: String, systemImage: String, locked: Bool, compact: Bool = false, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            let layout = compact
                ? AnyLayout(HStackLayout(spacing: 10)) : AnyLayout(VStackLayout(spacing: 6))
            layout {
                Image(systemName: systemImage)
                    .font(.title3)
                    .foregroundStyle(PnColor.brandLeafDeep)
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(PnColor.inkDefault)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, minHeight: compact ? 48 : 76)
            .background(PnColor.surfaceCard, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(PnColor.inkLine, lineWidth: 1))
            .overlay(alignment: .topTrailing) {
                if locked {
                    Image(systemName: "lock")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(PnColor.inkDefault)
                        .frame(width: 20, height: 20)
                        .background(Circle().fill(PnColor.surfaceCream))
                        .padding(7)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityValue(locked ? Strings.active.addScreenLockedA11y : "")
    }

    // MARK: - Recording

    func refreshVaultLink() {
        isVaultLinked = VaultInbox.live() != nil
    }

    /// The add screen is where the server's messages are read on their own, at most once a day, and only
    /// while recognition is in use here: a linked vault, and a meal (dish mode has no photo or dictation).
    func refreshServerNoticesIfDue() async {
        guard mode.showsCaptureTiles, isVaultLinked == true else { return }
        await ServerNoticeStore.shared.refreshIfDue()
    }

    /// The panel over the whole screen while Dicter records (`DictationPanel`).
    @ViewBuilder
    var dictationPanel: some View {
        if dictation.recorder.isRecording {
            DictationPanel(
                slot: slot, recorder: dictation.recorder,
                send: { dictation.stop(store: recognitionStore, coordinator: recognition) },
                erase: { dictation.erase() })
                .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                .alert(Strings.active.dictationEraseConfirmTitle, isPresented: $dictation.isConfirmingErase) {
                    Button(Strings.active.dictationErase, role: .destructive) { dictation.eraseNow() }
                    Button(Strings.active.dictationEraseKeep, role: .cancel) {}
                } message: {
                    Text(Strings.active.dictationEraseConfirmBody)
                }
        }
    }

    /// "Dictée envoyée · Annuler" for 5 s after a stop, or "Dictée effacée".
    @ViewBuilder
    var dictationSnackbar: some View {
        if let snackbar = dictation.sendFlow.snackbar {
            switch snackbar.kind {
            case .sent:
                UndoSnackbar(message: Strings.active.dictationSent) { dictation.sendFlow.undo() }.id(snackbar.id)
            case .erased:
                UndoSnackbar(message: Strings.active.dictationErased, undo: nil).id(snackbar.id)
            }
        }
    }

    // MARK: - Dictations and photos made here

    /// Dictations made here whose result is in and not yet taken.
    var readyDictationIds: [String] {
        dictation.recordedIds.filter {
            !handledDictations.contains($0) && recognitionStore.entry($0)?.state == .ready
        }
    }

    /// What the dictations made here are doing, under the search field: working, saved offline or failed. Ready
    /// ones go to `takeCapture` right away, so they do not show.
    var dictationStatus: some View {
        VStack(spacing: 8) {
            ForEach(followedDictationIds, id: \.self) { localId in
                if let entry = recognitionStore.entry(localId) { dictationRow(entry) }
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, followedDictationIds.isEmpty ? 0 : 8)
    }

    /// The dictations made here still to show: not yet added, and not waiting out their 5 s "Annuler".
    private var followedDictationIds: [String] {
        dictation.recordedIds.filter { !handledDictations.contains($0) && $0 != dictation.sendFlow.heldId }
    }

    @ViewBuilder
    private func dictationRow(_ entry: RecognitionEntry) -> some View {
        let t = Strings.active
        switch entry.state {
        case .pendingUpload where recognition.isOffline:
            dictationBanner(text: t.dictationSavedOffline)
        case .pendingUpload, .processing:
            analysingBanner
        case .needsRetry:
            dictationBanner(text: t.dictationFailed, action: (title: t.voiceRetry, run: {
                recognition.sendNow(entry.localId)
            }))
        case .unrecoverable:
            // Refused by the server's allow-list: say so rather than "failed".
            let text = entry.endReason == .notAllowed ? t.recognitionClosedBody : t.dictationFailed
            dictationBanner(text: text, action: (title: t.voiceDismiss, run: {
                handledDictations.insert(entry.localId)
                recognition.delete(entry.localId)
            }))
        case .ready:
            EmptyView()
        }
    }

    /// While the server works, the app icon writing at the banner's left stands for the wait. VoiceOver
    /// reads the banner as one element: the loader says the title, so the visible title is hidden from it.
    private var analysingBanner: some View {
        let t = Strings.active
        return HStack(spacing: 12) {
            LogoLoader(size: 64, label: t.dictationAnalyzing)
            VStack(alignment: .leading, spacing: 2) {
                Text(t.dictationAnalyzing)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(PnColor.inkDefault)
                    .accessibilityHidden(true)
                Text(t.dictationAnalyzingDetail)
                    .font(.caption)
                    .foregroundStyle(PnColor.inkSoft)
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(PnColor.surfaceCream)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    /// A dictation that is not being worked on: saved until the connection returns, or failed.
    private func dictationBanner(text: String, action: (title: String, run: () -> Void)? = nil) -> some View {
        HStack(spacing: 12) {
            Text(text).font(.footnote).foregroundStyle(PnColor.inkDefault)
            Spacer(minLength: 0)
            if let action { Button(action.title, action: action.run).font(.footnote.weight(.semibold)) }
        }
        .padding(12)
        .background(PnColor.surfaceCream)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    /// The library hands over the original file; it is decoded here and re-encoded (metadata dropped)
    /// before anything is stored or sent.
    private func submitLibraryPhoto(_ item: PhotosPickerItem) async {
        guard let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) else {
            dictation.errorMessage = Strings.active.photoSaveFailed
            return
        }
        dictation.submitPhoto(image, store: recognitionStore, coordinator: recognition)
    }

    private func micAlertBinding(_ alert: DictationSession.MicAlert) -> Binding<Bool> {
        Binding(get: { dictation.micAlert == alert }, set: { if !$0 { dictation.micAlert = nil } })
    }

    // MARK: - Presentations

    /// The camera, the library, the barcode scanner, the vault and their alerts.
    func capturePresentations(_ content: some View) -> some View {
        content
            .fullScreenCover(isPresented: $dictation.isTakingPhoto) {
                MealCameraView { image in
                    dictation.isTakingPhoto = false
                    if let image { dictation.submitPhoto(image, store: recognitionStore, coordinator: recognition) }
                }
                .ignoresSafeArea()
            }
            .photosPicker(isPresented: $dictation.isPickingFromLibrary, selection: $libraryPhoto, matching: .images)
            .onChange(of: libraryPhoto) { _, item in
                guard let item else { return }
                libraryPhoto = nil
                Task { await submitLibraryPhoto(item) }
            }
            .confirmationDialog(
                Strings.active.photoStart, isPresented: $dictation.isChoosingPhotoSource, titleVisibility: .hidden
            ) {
                if MealCameraView.isAvailable {
                    Button(Strings.active.photoTake) { dictation.choose(.camera) }
                }
                Button(Strings.active.photoChoose) { dictation.choose(.library) }
                Button(Strings.active.searchCancel, role: .cancel) {}
            }
            .alert(Strings.active.photoExplainerTitle, isPresented: $dictation.isExplainingPhoto) {
                Button(Strings.active.microphoneExplainerContinue) { dictation.continueFromPhotoExplainer() }
                Button(Strings.active.searchCancel, role: .cancel) {}
            } message: {
                Text(Strings.active.photoExplainerBody)
            }
            .alert(Strings.active.photoCameraDeniedTitle, isPresented: $dictation.isCameraDenied) {
                Button(Strings.active.scanSettingsOpenSettings) {
                    if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                }
                Button(Strings.active.searchCancel, role: .cancel) {}
            } message: {
                Text(Strings.active.photoCameraDeniedBody)
            }
            .fullScreenCover(isPresented: $isScanningBarcode) {
                BarcodeScanFlowView { suggestion in
                    add(suggestion)
                    isScanningBarcode = false
                }
            }
            .sheet(isPresented: $dictation.isShowingVault, onDismiss: refreshVaultLink) { VaultView() }
            .alert(Strings.active.recognitionNoticeTitle, isPresented: $dictation.isShowingClosed) {
                Button(Strings.active.rowConfirm, role: .cancel) {}
            } message: {
                Text(Strings.active.recognitionClosedBody)
            }
            .alert(Strings.active.captureVaultTitle, isPresented: $dictation.isExplainingVault) {
                Button(Strings.active.journalVaultCardAction) { dictation.setUpVault() }
                Button(Strings.active.journalVaultCardLater, role: .cancel) {}
            } message: {
                Text(Strings.active.captureVaultBody)
            }
            .alert(Strings.active.microphoneExplainerTitle, isPresented: micAlertBinding(.explainer)) {
                Button(Strings.active.microphoneExplainerContinue) {
                    dictation.requestMicrophone(store: recognitionStore, coordinator: recognition)
                }
                Button(Strings.active.searchCancel, role: .cancel) {}
            } message: {
                Text(Strings.active.microphoneExplainerBody)
            }
            .alert(Strings.active.microphoneDeniedTitle, isPresented: micAlertBinding(.denied)) {
                Button(Strings.active.scanSettingsOpenSettings) {
                    if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                }
                Button(Strings.active.searchCancel, role: .cancel) {}
            } message: {
                Text(Strings.active.microphoneDeniedBody)
            }
            .alert(
                Strings.active.errorsPrefix(dictation.errorMessage ?? ""),
                isPresented: Binding(
                    get: { dictation.errorMessage != nil }, set: { if !$0 { dictation.errorMessage = nil } })
            ) {
                Button(Strings.active.aboutClose, role: .cancel) {}
            }
    }
}
