// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// The photo and voice recognition notice (website#229) where its full text does not fit: an "i" button, or
/// the compact line followed by one, that opens the full text in a dialog. One tap away, wherever it is.
///
/// The full text is shown as is elsewhere: on the vault activation screen, in the photo and microphone
/// explainers before first use, and in the recognition server setting.
struct RecognitionNoticeButton: View {

    /// With the compact line ("Service expérimental et gratuit, à capacité limitée.") before the "i", the
    /// whole line being the button. Without it, the "i" alone, beside a line that says something else.
    var showsShortLine = false

    @State private var isShowingNotice = false

    var body: some View {
        let t = Strings.active
        Button {
            isShowingNotice = true
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                if showsShortLine {
                    Text(t.recognitionNoticeShort)
                        .font(.caption)
                        .foregroundStyle(PnColor.inkSoft)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Image(systemName: "info.circle")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(PnColor.inkSoft)
            }
            // The "i" alone is a small glyph: its tap area grows past it without moving the line around it.
            .padding(showsShortLine ? 0 : 12)
            .contentShape(Rectangle())
            .padding(showsShortLine ? 0 : -12)
        }
        .buttonStyle(.plain)
        // The short line is the label when shown; the "i" alone says what it opens.
        .accessibilityLabel(showsShortLine ? t.recognitionNoticeShort : t.recognitionNoticeMoreA11y)
        .accessibilityHint(showsShortLine ? t.recognitionNoticeMoreA11y : "")
        .accessibilityIdentifier("recognition-notice")
        .alert(t.recognitionNoticeTitle, isPresented: $isShowingNotice) {
            Button(t.rowConfirm, role: .cancel) {}
        } message: {
            Text(t.recognitionNoticeBody)
        }
    }
}
