// SPDX-License-Identifier: MPL-2.0

import SwiftUI
import UIKit
import PocketNutritionCore

/// The recognition server's most recent unseen message, under the capture tiles: "Message de {host}", the
/// title, two lines of the body ending on "… Lire la suite", and "J'ai compris". Unfolded, the whole body ends
/// on "Réduire" and the message's link, if any, shows as "En savoir plus".
///
/// Only the two text links fold and unfold: a tap anywhere else on the card does nothing, so reading it
/// never changes it by accident. The title, body and link are the server's, shown as plain text.
struct ServerNoticeCard: View {
    @Environment(\.pnTheme) private var theme

    let notice: ServerNotice
    /// The host of the server address set in Settings: the card's only name for the server.
    let host: String
    let onDismiss: () -> Void

    @State private var isExpanded = false
    @State private var link: OpenLinkRequest?

    var body: some View {
        let t = Strings.active
        VStack(alignment: .leading, spacing: 6) {
            Text(t.serverNoticeFrom(host))
                .font(.caption.weight(.semibold))
            .foregroundStyle(theme.onWarnSoft)
            Text(notice.title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(theme.onWarnSoft)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            FoldableNoticeBody(text: notice.body, isExpanded: $isExpanded)
            HStack(alignment: .center) {
                if isExpanded, let url = notice.url {
                    Button {
                        link = OpenLinkRequest(url: url, host: host)
                    } label: {
                        Label(t.serverNoticeLearnMore, systemImage: "arrow.up.right")
                            .labelStyle(TrailingIconLabelStyle())
                    }
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(theme.accent)
                    .accessibilityIdentifier("server-notice-learn-more")
                }
                Spacer(minLength: 8)
                Button(t.serverNoticeDismiss, action: onDismiss)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(theme.tint)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(theme.cardBackground))
                    .overlay(Capsule().stroke(PnColor.brandCarrot, lineWidth: 1))
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("server-notice-dismiss")
            }
            .padding(.top, 4)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.warnSoft, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(PnColor.brandCarrot, lineWidth: 1))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("server-notice")
        .openLinkConfirmation($link)
    }
}

/// "En savoir plus ↗": the text first, the arrow after it.
private struct TrailingIconLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 6) {
            configuration.title
            configuration.icon
        }
    }
}

/// The message body, folded to two lines that end on an inline "Lire la suite", or whole and ending on
/// "Réduire". A body that fits in two lines has neither.
///
/// SwiftUI cannot put a link after a truncation ellipsis, so the folded text is cut here: the longest
/// whole-word prefix that, followed by "… Lire la suite", still fits in two lines at the current width and
/// text size. The links are markdown-free `AttributedString` links whose tap only toggles the fold.
private struct FoldableNoticeBody: View {
    @Environment(\.pnTheme) private var theme

    let text: String
    @Binding var isExpanded: Bool

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var width: CGFloat = 0

    private static let foldedLines = 2
    private static let toggleURL = URL(string: "pocketnutrition-notice:toggle")!

    var body: some View {
        Text(attributed)
            .font(.footnote)
            .foregroundStyle(theme.onWarnSoft)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .onGeometryChange(for: CGFloat.self, of: { $0.size.width }, action: { width = $0 })
            .environment(\.openURL, OpenURLAction { _ in
                isExpanded.toggle()
                return .handled
            })
            .accessibilityIdentifier(isExpanded ? "server-notice-body-unfolded" : "server-notice-body")
    }

    private var attributed: AttributedString {
        let t = Strings.active
        if isExpanded {
            return AttributedString(text + " ") + toggle(t.serverNoticeShowLess)
        }
        guard width > 0, !fits(text) else { return AttributedString(text) }
        // A no-break space keeps "Lire la suite" on the line of the "…" it follows.
        let ellipsis = "…\u{00A0}"
        return AttributedString(foldedPrefix(suffix: ellipsis + t.serverNoticeReadMore) + ellipsis)
            + toggle(t.serverNoticeReadMore)
    }

    private func toggle(_ label: String) -> AttributedString {
        var link = AttributedString(label)
        link.link = Self.toggleURL
        link.foregroundColor = theme.accent
        link.font = .footnote.weight(.semibold)
        return link
    }

    /// The longest prefix, cut at a word, that leaves room for `suffix` within the folded lines.
    private func foldedPrefix(suffix: String) -> String {
        let characters = Array(text)
        var low = 0
        var high = characters.count
        while low < high {
            let mid = (low + high + 1) / 2
            if fits(String(characters[..<mid]) + suffix) { low = mid } else { high = mid - 1 }
        }
        var prefix = String(characters[..<low])
        if low < characters.count, let space = prefix.lastIndex(where: { $0.isWhitespace }) {
            prefix = String(prefix[..<space])
        }
        // "…" follows: a trailing comma or space before it would read as a typo.
        while let last = prefix.last, last.isWhitespace || last.isPunctuation { prefix.removeLast() }
        return prefix
    }

    private func fits(_ candidate: String) -> Bool {
        let font = UIFont.preferredFont(
            forTextStyle: .footnote,
            compatibleWith: UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(dynamicTypeSize)))
        // A little narrower than the view: SwiftUI and TextKit do not wrap at exactly the same point, and
        // erring this way only cuts a word earlier.
        let bounds = (candidate as NSString).boundingRect(
            with: CGSize(width: max(1, width - 8), height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: font], context: nil)
        // Half a line of slack: TextKit's line height and the font's differ by a rounding, never by half a line.
        return bounds.height < font.lineHeight * (CGFloat(Self.foldedLines) + 0.5)
    }
}
