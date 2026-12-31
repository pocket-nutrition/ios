// SPDX-License-Identifier: MPL-2.0

import Observation
import PocketNutritionCore
import PocketNutritionVault
import SwiftUI
import UIKit

/// A `pocketnutrition://servers` link opened with the app, usually by scanning a QR code: one
/// confirmation listing its servers, then the settings, then the vault screen when the link chose a vault.
/// Nothing is saved before "Accepter". The rules are Core's `ServerLink.swift`; the key never leaves it for a
/// message or a log.
///
/// It shows in windows of its own: a link can arrive while a sheet or the add screen covers the tabs, where
/// nothing presented by the tabs would appear. Messages have theirs, above the vault screen's: a second link
/// that is refused must not throw away an account being created there.
@MainActor
@Observable
final class ServerLinkFlow {

    static let shared = ServerLinkFlow()

    /// Bumped when servers were changed, and when the vault screen it opened closes: the server screens read
    /// their settings again.
    private(set) var revision = 0
    /// Bumped when a link chose the vault: a vault screen already open closes.
    private(set) var vaultRevision = 0

    @ObservationIgnored private var messageWindow: UIWindow?
    @ObservationIgnored private var vaultWindow: UIWindow?
    /// The vault screen last opened: a sign-in under way there decides which vault this phone is linked to.
    @ObservationIgnored weak var vaultModel: VaultAccountModel?
    @ObservationIgnored private var makeVaultScreen: (() -> AnyView)?

    func open(_ raw: String, vaultScreen: @escaping () -> AnyView) {
        makeVaultScreen = vaultScreen
        let t = Strings.active
        guard let link = parseServerLink(raw) else {
            return showMessage(t.serverLinkInvalidTitle, [t.serverLinkInvalidBody, t.serverLinkUnchanged])
        }
        let alert = UIAlertController(
            title: t.serverLinkTitle, message: Self.confirmationMessage(link), preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: t.openLinkCancel, style: .cancel) { _ in self.closeMessage() })
        alert.addAction(UIAlertAction(title: t.serverLinkAccept, style: .default) { _ in
            self.closeMessage()
            Task { await self.accept(link) }
        })
        present(alert)
    }

    /// Each server by purpose and address, then the warning.
    private static func confirmationMessage(_ link: ServerLink) -> String {
        let t = Strings.active
        let servers = link.entries.map { entry in
            let purpose = switch entry.server {
            case .nutrition: t.serversNutritionTitle
            case .vault: t.vaultTitle
            case .recognition: t.serversRecognitionTitle
            }
            return "\(purpose)\n\(entry.address)"
        }
        return (servers + [t.serverLinkWarning]).joined(separator: "\n\n")
    }

    private func accept(_ link: ServerLink) async {
        while vaultModel?.isWorking == true { try? await Task.sleep(for: .milliseconds(100)) }
        let outcome = applyServerLink(
            link, linkedVault: VaultSessionStore(secrets: KeychainSecretStore.vaultSession).load()?.serverURL,
            saveRecognition: { url, key in
                (try? RecognitionSettings.save(urlText: url.absoluteString, apiKey: key ?? "")) != nil
            },
            saveNutrition: { ApiSettings.setCustomBaseURL($0.absoluteString) },
            saveVault: { VaultSettings.remember(serverURL: $0.absoluteString) })
        let t = Strings.active
        guard case .applied(let vault) = outcome else {
            return showMessage(t.serverLinkInvalidTitle, [t.serversKeySaveFailed, t.serverLinkUnchanged])
        }
        revision += 1
        // As a save on the recognition screen does: its card and messages are read at once.
        if link.recognition != nil { Task { await ServerNoticeStore.shared.refresh() } }
        switch vault {
        case .unchanged:
            break
        case .open:
            vaultRevision += 1
            showVault()
        case .kept(let current, let requested, let recognitionMayRefuse):
            showMessage(
                t.serverLinkVaultKeptTitle,
                [t.serverLinkVaultKept(current: current, requested: requested)]
                    + (recognitionMayRefuse ? [t.serverLinkRecognitionMayRefuse] : []))
        }
    }

    private func showMessage(_ title: String, _ paragraphs: [String]) {
        let alert = UIAlertController(title: title, message: paragraphs.joined(separator: "\n\n"), preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: Strings.active.rowConfirm, style: .cancel) { _ in self.closeMessage() })
        present(alert)
    }

    // MARK: - The windows

    private func present(_ alert: UIAlertController) {
        closeMessage()
        messageWindow = makeWindow(level: .normal + 2, showing: alert)
    }

    private func closeMessage() {
        messageWindow?.isHidden = true
        messageWindow = nil
    }

    /// Replaces the vault screen an earlier link opened.
    private func showVault() {
        guard let makeVaultScreen else { return }
        closeVault()
        vaultWindow = makeWindow(level: .normal + 1, showing: VaultSheetController(rootView: makeVaultScreen()) { [weak self] in
            self?.revision += 1
            self?.closeVault()
        })
    }

    private func closeVault() {
        vaultWindow?.isHidden = true
        vaultWindow = nil
    }

    private func makeWindow(level: UIWindow.Level, showing controller: UIViewController) -> UIWindow? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard let scene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first else { return nil }
        let window = UIWindow(windowScene: scene)
        window.windowLevel = level
        // The theme's appearance and tint, which the pages' own window has from `RootTabView`.
        let theme = ThemeSettings.shared.current
        window.overrideUserInterfaceStyle = theme.isDark ? .dark : .light
        window.tintColor = UIColor(theme.tint)
        window.backgroundColor = .clear
        window.rootViewController = UIViewController()
        window.makeKeyAndVisible()
        window.rootViewController?.present(controller, animated: true)
        return window
    }
}

/// The vault screen as a sheet, saying when it has closed, whichever way: its button or a swipe.
private final class VaultSheetController: UIHostingController<AnyView> {

    private let onClosed: () -> Void

    init(rootView: AnyView, onClosed: @escaping () -> Void) {
        self.onClosed = onClosed
        super.init(rootView: rootView)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used from a storyboard") }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        // Not when a screen is presented over it (a share sheet, two-factor settings).
        if isBeingDismissed { onClosed() }
    }
}
