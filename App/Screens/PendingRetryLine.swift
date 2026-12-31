// SPDX-License-Identifier: MPL-2.0

import SwiftUI
import PocketNutritionCore

/// The line under a slot, in a food's sheet and in the add screen's strip while a food waits for its figures:
///
/// ```
/// ☁︎ Hors ligne · nouvel essai dans 24 s          Réessayer
/// ```
///
/// "Serveur injoignable" when the phone is online but the API did not answer, "calcul…" during an attempt.
/// The countdown changes every second on screen only: VoiceOver reads a fixed "nouvel essai dans moins de
/// 30 secondes". "Réessayer" asks at once and restarts the countdown. Shown where
/// `SlotFoodEditor.showsRetryLine(for:)` says so.
struct PendingRetryLine: View {
    @Environment(\.pnTheme) private var theme
    @Environment(SlotFoodEditor.self) private var editor

    var body: some View {
        let s = Strings.active
        switch editor.retry.schedule.phase {
        case .idle:
            EmptyView()
        case .attempting:
            line(s.slotFoodsComputing, accessibility: s.slotFoodsComputing, canRetry: false)
        case .waiting(let reason, let next):
            // Ticks on the countdown's own whole seconds, counted from the failure 30 s before `next`.
            TimelineView(.periodic(from: Date(timeIntervalSince1970: next - PendingRetry.interval), by: 1)) { context in
                let seconds = editor.retry.schedule.secondsLeft(now: context.date.timeIntervalSince1970) ?? 0
                line(s.slotFoodRetry(reason, seconds: seconds), accessibility: s.slotFoodRetryA11y(reason), canRetry: true)
            }
        }
    }

    private func line(_ text: String, accessibility: String, canRetry: Bool) -> some View {
        HStack(alignment: .center, spacing: 4) {
            Label(text, systemImage: "icloud.slash")
                .font(.caption)
                .monospacedDigit()
                .foregroundStyle(theme.foregroundSoft)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityLabel(accessibility)
                .accessibilityIdentifier("pending-retry-status")
            Button(Strings.active.errorsRetry) { editor.retry.retryNow() }
                .font(.caption.weight(.semibold))
                .foregroundStyle(canRetry ? theme.tint : theme.foregroundSoft)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
                .disabled(!canRetry)
                .accessibilityIdentifier("pending-retry-button")
        }
    }
}
