// SPDX-License-Identifier: MPL-2.0

import Foundation

/// The web viewer of the journal (`vault-web`). It reads the official vault only: its page is
/// built for one vault address and its content security policy allows no other. So the apps point to it for
/// an account on the official vault, and to nothing for a self-hosted one, whose owner runs their own
/// viewer at an address the apps do not know. Same rule as Android's `journalViewerUrl`.
///
/// The viewer is for a computer: the app already shows the journal on the phone. So the vault screen names
/// its address as text and offers to send the link, rather than opening it in the phone's browser.
public enum JournalViewer {
    public static let officialURL = URL(string: "https://me.pocketnutrition.org")!
    public static let officialVaultHost = "vault.pocketnutrition.org"
}

/// The viewer for an account on `vaultServerURL`, or nil when there is none.
public func journalViewerURL(vaultServerURL: URL) -> URL? {
    guard vaultServerURL.scheme?.lowercased() == "https",
          vaultServerURL.host?.lowercased() == JournalViewer.officialVaultHost,
          vaultServerURL.port == nil || vaultServerURL.port == 443
    else { return nil }
    return JournalViewer.officialURL
}

/// The viewer's address as the vault screen writes it, the way one types it into a browser: no scheme.
public func journalViewerAddress(_ viewer: URL) -> String {
    viewer.host ?? viewer.absoluteString
}

/// What "Send the link" shares: the message, then the viewer's full URL on a line of its own, so mail,
/// messages and notes turn it into a link. Same text as Android's `journalViewerShareText`.
public func journalViewerShareText(message: String, viewer: URL) -> String {
    "\(message)\n\(viewer.absoluteString)"
}
