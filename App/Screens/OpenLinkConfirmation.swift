// SPDX-License-Identifier: MPL-2.0

import SwiftUI
import UIKit

/// A link a recognition server gave the app, about to be opened: the message's "En savoir plus" or the
/// server card's privacy policy. `host` names the server it came from.
struct OpenLinkRequest: Identifiable, Equatable {
    let url: URL
    let host: String
    var id: String { url.absoluteString }
}

extension View {
    /// Asks before leaving the app for an address that came from a server: who gave it, then the address
    /// itself in full, so the person sees where it leads. "Ouvrir" hands it to the system browser.
    func openLinkConfirmation(_ request: Binding<OpenLinkRequest?>) -> some View {
        let t = Strings.active
        return alert(
            t.openLinkTitle,
            isPresented: Binding(get: { request.wrappedValue != nil }, set: { if !$0 { request.wrappedValue = nil } }),
            presenting: request.wrappedValue
        ) { link in
            Button(t.openLinkCancel, role: .cancel) {}
            Button(t.openLinkOpen) { UIApplication.shared.open(link.url) }
        } message: { link in
            Text(t.openLinkBody(link.host) + "\n\n" + link.url.absoluteString)
        }
    }
}
