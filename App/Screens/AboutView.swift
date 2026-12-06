// SPDX-License-Identifier: MPL-2.0

import SwiftUI
import PocketNutritionCore

/// What the app owes the person holding it.
///
/// This screen is not "nice to have" — four separate obligations land on it, and each one is a
/// shipping blocker rather than a polish item:
///
/// 1. **MPL-2.0 §3.2.** The licence covers the *executable*, not only the repository. Someone who
///    installed the app from a store is a recipient of covered software and must be told how to
///    obtain its source. A LICENSE file in a Gitea repo reaches developers; it does not reach them.
/// 2. **The data sources' attributions.** Each source asks for its own: the Open Database License a
///    notice that the content comes from Open Food Facts and is available under that licence, with
///    links (§4.3); CC BY-SA a credit and the licence link for the product photos; the Open
///    Government Licence its statement and a link; the Licence Ouverte the source and its date; USDA
///    and EFSA to be named as the source. Showing the data with no credit is a licence breach.
/// 3. **The third-party notices.** The ISC licence of libsodium and swift-sodium asks for its
///    copyright and permission notice in all copies, and the app is a copy; CC BY 3.0 US asks for the
///    author, the title and the licence link of the wordlist.
/// 4. **A reachable privacy policy.** App Store Connect and Play Console both refuse a listing
///    without one. The in-app link is not itself the requirement — the hosted URL is — but an app
///    that only declares the policy in a console field and never shows it to the user is answering
///    the reviewer rather than the user.
///
/// WHAT THIS SCREEN MUST NOT DO
/// The copy here is a *summary* of the hosted policy. If the two ever disagree, the app is making a
/// privacy claim nobody reviewed. `about.privacySummary` is deliberately shown with
/// `about.privacyNetwork` and `aboutPrivacyVault`: the first paragraph alone reads as "nothing ever
/// leaves the phone", which is false — searching and analysing both make requests, and with a vault
/// account recordings, photos and an encrypted journal copy leave it too. Ship the three or none.
struct AboutView: View {

    @Environment(\.openURL) private var openURL

    /// Set when no mail app took the `mailto:` link and the address went to the clipboard instead.
    @State private var isSupportAddressCopied = false

    /// Pushed from the Réglages tab's last row, so it has the back button and no stack of its own.
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                privacySection
                contactSection
                sourcesSection
                licenceSection
                thirdPartySection
            }
            .padding(20)
        }
        .background(PnColor.surfacePaper)
        .navigationTitle(Strings.active.aboutTitle)
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Sections

    private var header: some View {
        VStack(spacing: 4) {
            // Decoration for VoiceOver: the name below says it.
            LogoIcon(size: 72)
                .accessibilityHidden(true)
                .padding(.bottom, 8)
            Text(Strings.active.brand)
                .font(.title2.weight(.semibold))
                .foregroundStyle(PnColor.inkDefault)
            Text(Strings.active.aboutVersion(Self.marketingVersion))
                .font(.footnote)
                .foregroundStyle(PnColor.inkSoft)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.bottom, 4)
    }

    private var privacySection: some View {
        section(Strings.active.aboutPrivacyTitle) {
            paragraph(Strings.active.aboutPrivacySummary)
            paragraph(Strings.active.aboutPrivacyNetwork)
            paragraph(Strings.active.aboutPrivacyVault)
            link(Strings.active.aboutPrivacyLink, Self.privacyPolicyURL)
        }
    }

    /// The support address (website#142). App Review guideline 1.5 asks for a way to reach the developer,
    /// and the store's support URL alone sends people out of the app to find one.
    private var contactSection: some View {
        section(Strings.active.aboutContactTitle) {
            paragraph(Strings.active.aboutContactBody)
            Button(action: writeToSupport) {
                HStack(spacing: 6) {
                    Text(Self.supportAddress)
                        .font(.footnote.weight(.medium))
                    Image(systemName: "envelope")
                        .font(.footnote)
                    Spacer(minLength: 0)
                }
                .foregroundStyle(PnColor.brandLeafDeep)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if isSupportAddressCopied {
                paragraph(Strings.active.aboutContactCopied)
            }
        }
    }

    /// Opens a new message in the mail app. A phone without one (Mail can be deleted) refuses the link:
    /// the address then goes to the clipboard, so the row is never a dead tap.
    private func writeToSupport() {
        openURL(Self.supportMailURL) { accepted in
            guard !accepted else { return }
            UIPasteboard.general.string = Self.supportAddress
            isSupportAddressCopied = true
        }
    }

    private var sourcesSection: some View {
        section(Strings.active.aboutSourcesTitle) {
            paragraph(Strings.active.aboutSourcesIntro)
            ForEach(Strings.active.aboutSources, id: \.self) { source in
                richParagraph(source)
            }
            paragraph(Strings.active.aboutSourcesNoEndorsement)
        }
    }

    private var licenceSection: some View {
        section(Strings.active.aboutLicenceTitle) {
            richParagraph(Strings.active.aboutLicenceBody)
            link(Strings.active.aboutSourceLink, Self.sourceURL)
            richParagraph(Strings.active.aboutLicenceServers)
        }
    }

    /// What, other than our own code, is in the binary. The notices are legal text and stay in English,
    /// as their authors wrote them.
    private var thirdPartySection: some View {
        section(Strings.active.aboutThirdPartyTitle) {
            paragraph(Strings.active.aboutThirdPartyIntro)
            ForEach(Self.iscComponents, id: \.name) { component in
                Text("\(component.name) — ISC License")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(PnColor.inkDefault)
            }
            Text(Self.iscNotice)
                .font(.caption2)
                .foregroundStyle(PnColor.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(PnColor.surfaceCream)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .textSelection(.enabled)
            richParagraph(Strings.active.aboutWordlistCredit)
        }
    }

    // MARK: - Building blocks

    private func section(
        _ title: String,
        @ViewBuilder _ content: () -> some View
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(PnColor.brandLeafDeep)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .pnCard()
    }

    private func paragraph(_ text: String) -> some View {
        Text(text)
            .font(.footnote)
            .foregroundStyle(PnColor.inkSoft)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// A paragraph with inline links, written as Markdown in the string tables. A licence that asks for
    /// a link to its text gets one where it is named, not in a list of URLs further down. The links
    /// are underlined: colour alone would not mark them for everyone.
    private func richParagraph(_ markdown: String) -> some View {
        Text(Self.attributed(markdown))
            .font(.footnote)
            .foregroundStyle(PnColor.inkSoft)
            .tint(PnColor.brandLeafDeep)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private static func attributed(_ markdown: String) -> AttributedString {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        // A string that does not parse is shown as written rather than dropped: a credit must not vanish.
        guard var text = try? AttributedString(markdown: markdown, options: options) else {
            return AttributedString(markdown)
        }
        for run in text.runs where run.link != nil {
            text[run.range].underlineStyle = .single
        }
        return text
    }

    /// A tappable row rather than a `Link`: the whole line is the target, so it clears the 44 pt
    /// minimum without the caller having to think about it.
    private func link(_ label: String, _ url: URL) -> some View {
        Button {
            openURL(url)
        } label: {
            HStack(spacing: 6) {
                Text(label)
                    .font(.footnote.weight(.medium))
                Image(systemName: "arrow.up.right.square")
                    .font(.footnote)
                Spacer(minLength: 0)
            }
            .foregroundStyle(PnColor.brandLeafDeep)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Constants

    /// Read from the bundle rather than hardcoded, so it cannot disagree with what the store shows.
    /// `CFBundleShortVersionString` is `MARKETING_VERSION` — CalVer, e.g. 2026.08.3.
    private static var marketingVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"
    }

    /// The same URL the App Store Connect listing declares. Force-unwrapped deliberately: these are
    /// two compile-time literals, and a typo should be caught by the launch of the screen in review
    /// rather than silently rendering a dead row.
    private static let privacyPolicyURL = URL(string: "https://pocketnutrition.org/privacy.html")!

    private static let sourceURL = URL(string: "https://github.com/pocket-nutrition/ios")!

    /// The same address the website's support page gives (pocketnutrition.org/support).
    private static let supportAddress = "support@pocketnutrition.org"

    private static let supportMailURL = URL(string: "mailto:\(supportAddress)")!

    /// The code shipped in the binary that is not our own, with the copyright notice of each, copied
    /// from the `LICENSE` file of the version in use: swift-sodium 0.11.0 (`Package.resolved`) and the
    /// libsodium 1.0.22 it bundles. Legal text, not translatable copy, so it lives here rather than in
    /// the string tables. A version bump means reading both files again: the years change.
    ///
    /// The third component, the EFF wordlist under `Sources/`, is data and is credited from the string
    /// tables (`aboutWordlistCredit`), because CC BY asks for a credit, not for a notice.
    private static let iscComponents: [(name: String, copyright: String)] = [
        (name: "libsodium", copyright: "Copyright (c) 2013-2026 Frank Denis <j at pureftpd dot org>"),
        (name: "swift-sodium", copyright: "Copyright (c) 2014-2026, Frank Denis <j at pureftpd dot org>"),
    ]

    /// "The above copyright notice and this permission notice [must] appear in all copies": each
    /// component's copyright line, then the permission notice the two share word for word.
    private static let iscNotice: String =
        iscComponents.map { "\($0.name)\n\($0.copyright)" }.joined(separator: "\n\n") + "\n\n" + """
        Permission to use, copy, modify, and/or distribute this software for any purpose with or without \
        fee is hereby granted, provided that the above copyright notice and this permission notice \
        appear in all copies.

        THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES WITH REGARD TO THIS \
        SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE \
        AUTHOR BE LIABLE FOR ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES \
        WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN AN ACTION OF CONTRACT, \
        NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF OR IN CONNECTION WITH THE USE OR PERFORMANCE \
        OF THIS SOFTWARE.
        """
}
