// SPDX-License-Identifier: MPL-2.0

import SwiftUI

extension Text {

    /// A text that may hold grouped figures ("1 148 kcal"), with every U+202F NARROW NO-BREAK SPACE drawn in
    /// the serif (website#227).
    ///
    /// `grouped-number` separates French thousands with U+202F. SF Pro draws that space at about a ninth of
    /// an em, so a semibold "1 148" reads "1148"; New York, the app's serif, draws it at about a fifth, and the
    /// gap shows. The string is unchanged (VoiceOver, the vectors and the UI tests see the same text): only
    /// that one glyph changes face, at whatever size and weight the text gets. In a serif text it changes
    /// nothing, and a text without U+202F (English, or a figure under 1 000) is a plain verbatim text.
    init(figures string: String) {
        let parts = string.split(separator: "\u{202F}", omittingEmptySubsequences: false)
        self = parts.dropFirst().reduce(Text(verbatim: String(parts[0]))) { text, part in
            text + Text(verbatim: "\u{202F}").fontDesign(.serif) + Text(verbatim: String(part))
        }
    }
}
