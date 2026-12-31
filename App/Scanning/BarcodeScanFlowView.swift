// SPDX-License-Identifier: MPL-2.0

import SwiftUI
import VisionKit
import PocketNutritionCore

/// Everything the barcode-scan button needs: the permission state machine, the live scanner, and the
/// lookup against `GET /ingredients/barcode/{ean13}`.
///
/// Kept as its own view rather than more `@State` on `MealBuilderView` — that view is already large
/// and unrelated to a six-branch permission flow. `MealBuilderView` only ever sees one `Bool`
/// (`isScanningBarcode`) and this closure.
///
/// Presented with `.fullScreenCover`, which recreates this view's state on every presentation. That is
/// what makes "denied, granted via Settings, tapped again" and "already granted" behave correctly with
/// no `scenePhase` observer: `stage` is computed fresh from `authorizer.status()` in `.onAppear` every
/// single time the flow opens, and the retry is always a new user-initiated tap of the camera button —
/// never something that must react the instant the user leaves Settings.
struct BarcodeScanFlowView: View {
    let onFound: (IngredientSuggestion) -> Void

    private let authorizer: any CameraAuthorizing = AVFoundationCameraAuthorizer()

    @Environment(\.pnTheme) private var theme
    @Environment(\.dismiss) private var dismiss
    @State private var stage: Stage = .checking
    /// The code the catalogue did not know, so it can be reported once with "Report this product".
    @State private var notFoundCode: String?
    @State private var report: ReportState = .idle
    @State private var isShowingVault = false

    /// The report of `notFoundCode`.
    private enum ReportState: Equatable {
        case idle
        case sending
        case sent
        /// No linked vault account: the card explains it and offers to create one.
        case accountNeeded
        case refused(ReportRefusal)
    }

    private enum Stage: Equatable {
        case checking
        case unavailable
        case explainer
        case deniedGoToSettings
        case scanning
        case lookingUp
        case notFound
        case failed(String)
    }

    var body: some View {
        ZStack {
            PnColor.surfaceInverse.ignoresSafeArea()

            switch stage {
            case .checking:
                ProgressView().tint(.white)

            case .unavailable:
                messageCard(
                    title: Strings.active.scanUnavailableTitle,
                    body: Strings.active.scanUnavailable,
                    primaryTitle: Strings.active.aboutClose,
                    primaryAction: { dismiss() }
                )

            case .explainer:
                messageCard(
                    title: Strings.active.scanExplainerTitle,
                    body: Strings.active.scanExplainerBody,
                    primaryTitle: Strings.active.scanExplainerContinue,
                    primaryAction: requestAccess,
                    secondaryTitle: Strings.active.scanExplainerNotNow,
                    secondaryAction: { dismiss() }
                )

            case .deniedGoToSettings:
                messageCard(
                    title: Strings.active.scanSettingsTitle,
                    body: Strings.active.scanSettingsBody,
                    primaryTitle: Strings.active.scanSettingsOpenSettings,
                    primaryAction: openSettings,
                    secondaryTitle: Strings.active.searchCancel,
                    secondaryAction: { dismiss() }
                )

            // One switch arm for both stages, not two: a `switch` case change is a branch change, and
            // SwiftUI is free to tear down and rebuild a view whose branch changed — which here would
            // restart the live camera right as a lookup begins. `lookUp`'s own guard is what actually
            // stops a second addition; this just avoids the camera visibly restarting for no reason.
            case .scanning, .lookingUp:
                ZStack {
                    scannerLayer
                    if stage == .lookingUp {
                        // On a light card like this flow's others: the loader's tile is the dark green
                        // this wait used to sit on, and would vanish into it. The loader says the words
                        // below it to VoiceOver, so they are read once.
                        VStack(spacing: 12) {
                            LogoLoader(size: 48, label: Strings.active.scanLookingUp)
                            Text(Strings.active.scanLookingUp)
                                .foregroundStyle(theme.foreground)
                                .accessibilityHidden(true)
                        }
                        .padding(20)
                        .pnCard()
                    }
                }

            case .notFound where report == .accountNeeded:
                messageCard(
                    title: Strings.active.feedbackAccountTitle,
                    body: Strings.active.feedbackAccountBody,
                    primaryTitle: Strings.active.feedbackAccountAction,
                    primaryAction: { isShowingVault = true },
                    secondaryTitle: Strings.active.searchCancel,
                    secondaryAction: { report = .idle }
                )

            case .notFound:
                messageCard(
                    title: Strings.active.scanNotFoundTitle,
                    body: notFoundBody,
                    primaryTitle: Strings.active.errorsRetry,
                    primaryAction: { stage = .scanning },
                    secondaryTitle: Strings.active.searchCancel,
                    secondaryAction: { dismiss() },
                    tertiaryTitle: notFoundCode == nil ? nil : reportTitle,
                    tertiaryAction: report == .sent || report == .sending ? nil : { reportMissing() }
                )

            case .failed(let message):
                messageCard(
                    title: Strings.active.scanErrorTitle,
                    body: Strings.active.errorsPrefix(message),
                    primaryTitle: Strings.active.errorsRetry,
                    primaryAction: { stage = .scanning },
                    secondaryTitle: Strings.active.searchCancel,
                    secondaryAction: { dismiss() }
                )
            }
        }
        .onAppear(perform: evaluateAccess)
        // With an account now linked, the report the person asked for goes out without a second tap.
        .sheet(isPresented: $isShowingVault, onDismiss: { if ReportSender.hasAccount { reportMissing() } }) { VaultView().pnSheet() }
    }

    private var notFoundBody: String {
        guard case .refused(let refusal) = report else { return Strings.active.scanNotFound }
        return Strings.active.reportRefusalText(refusal)
    }

    private var reportTitle: String {
        switch report {
        case .sent: Strings.active.scanReportSent
        case .sending: Strings.active.feedbackSubmitting
        case .idle, .accountNeeded, .refused: Strings.active.scanReport
        }
    }

    // MARK: - Scanner

    private var scannerLayer: some View {
        ZStack(alignment: .topTrailing) {
            BarcodeScannerView(onDetect: lookUp)
                .ignoresSafeArea()
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.title)
                    .foregroundStyle(.white, .black.opacity(0.4))
            }
            .padding(20)
        }
    }

    // MARK: - Permission state machine

    private func evaluateAccess() {
        guard DataScannerViewController.isSupported, DataScannerViewController.isAvailable else {
            stage = .unavailable
            return
        }
        switch authorizer.status() {
        case .authorized: stage = .scanning
        case .notDetermined: stage = .explainer
        case .denied, .restricted: stage = .deniedGoToSettings
        @unknown default: stage = .deniedGoToSettings
        }
    }

    /// Called only from `.explainer`, i.e. only when `status()` was `.notDetermined` — the one case
    /// where the OS dialog is guaranteed to actually appear. Once denied, iOS never shows it again for
    /// this app, so every other branch goes straight to `.deniedGoToSettings` instead of calling this.
    private func requestAccess() {
        Task {
            let granted = await authorizer.requestAccess()
            stage = granted ? .scanning : .deniedGoToSettings
        }
    }

    private func openSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }

    // MARK: - Lookup

    /// The real guard against a second detection turning into a second addition. `BarcodeScannerView`'s
    /// `Coordinator` also guards this with its own `hasFired` flag plus `stopScanning()`, but that
    /// protection lives on the camera view, which SwiftUI can recreate (with a fresh, unfired
    /// coordinator) across a state change — and the scanned product is almost certainly still in frame
    /// when that happens, so a recreated camera detects it again immediately. `stage` belongs to this
    /// view, not the camera view, so it stays correct regardless of what the camera view does.
    private func lookUp(_ payload: String) {
        guard stage == .scanning else { return }
        // A defensive length/digit check before calling the server. `DataScannerViewController`
        // already validates the EAN-13 check digit before reporting a match at all, so a payload
        // failing this is effectively unreachable — treated the same as "not in the catalogue" rather
        // than invented copy for a case that shouldn't occur.
        guard payload.count == 13, payload.allSatisfy(\.isNumber) else {
            stage = .notFound
            return
        }
        stage = .lookingUp
        let lang = LanguageSettings.shared.effective
        Task {
            do {
                if let suggestion = try await PocketNutritionApi.shared.lookupBarcode(payload, lang: lang) {
                    onFound(suggestion)
                } else {
                    if notFoundCode != payload { report = .idle }
                    notFoundCode = payload
                    stage = .notFound
                }
            } catch {
                stage = .failed(Strings.active.failureText(error))
            }
        }
    }

    /// Tells the catalogue team this barcode is missing. Only the code is sent, with the linked account's
    /// report token; adding the product properly is Knowledge's job, not a client-side guess.
    private func reportMissing() {
        guard let code = notFoundCode else { return }
        guard ReportSender.hasAccount else {
            report = .accountNeeded
            return
        }
        report = .sending
        Task {
            let outcome: ReportState
            do {
                try await ReportSender.send(FeedbackRequest(
                    name: "EAN \(code)", ingredientId: nil, corrections: [], comment: "Barcode not found in the catalogue: \(code)",
                    cookingMethod: nil, measuredState: nil, source: "barcode"))
                outcome = .sent
            } catch let refusal as ReportRefusal {
                outcome = .refused(refusal)
            } catch {
                outcome = .refused(.unavailable)
            }
            // Another product may have been scanned meanwhile: this answer is not about it.
            if notFoundCode == code { report = outcome }
        }
    }

    // MARK: - Shared card layout

    @ViewBuilder
    private func messageCard(
        title: String,
        body: String,
        primaryTitle: String,
        primaryAction: @escaping () -> Void,
        secondaryTitle: String? = nil,
        secondaryAction: (() -> Void)? = nil,
        tertiaryTitle: String? = nil,
        tertiaryAction: (() -> Void)? = nil
    ) -> some View {
        VStack(spacing: 16) {
            Image(systemName: "barcode.viewfinder")
                .font(.system(size: 40))
                .foregroundStyle(theme.accent)
            Text(title)
                .font(.title3.weight(.semibold))
                .foregroundStyle(theme.foreground)
                .multilineTextAlignment(.center)
            Text(body)
                .font(.subheadline)
                .foregroundStyle(theme.foregroundSoft)
                .multilineTextAlignment(.center)

            Button(primaryTitle, action: primaryAction)
                .buttonStyle(PrimaryButtonStyle())

            if let secondaryTitle, let secondaryAction {
                Button(secondaryTitle, action: secondaryAction)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(theme.foregroundSoft)
            }

            if let tertiaryTitle {
                Button(tertiaryTitle) { tertiaryAction?() }
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(tertiaryAction == nil ? theme.foregroundSoft : theme.tint)
                    .disabled(tertiaryAction == nil)
            }
        }
        .padding(24)
        .pnCard(cornerRadius: 20)
        .padding(32)
    }
}
