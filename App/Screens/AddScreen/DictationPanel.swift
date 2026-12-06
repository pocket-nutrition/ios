// SPDX-License-Identifier: MPL-2.0

import SwiftUI
import PocketNutritionCore

/// The dictation panel (website#202, variant B): what Dicter opens while it records, inset at the bottom of the
/// add screen over a scrim. "Dictée · Dîner", one hint, a ring with the seconds out of 60, the input level, one
/// wide "Arrêter et envoyer" and "Effacer" under it. A swipe does nothing: the panel ends with a button, 60 s,
/// or the screen being left (which stops and keeps the clip).
///
/// From 50 s the ring and "encore N s" turn amber and the hint says the clip stops and sends at 60 s; VoiceOver
/// hears it once.
struct DictationPanel: View {
    let slot: MealSlot
    let recorder: VoiceRecorder
    let send: () -> Void
    let erase: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var phase: DictationPhase { DictationClock.phase(elapsed: recorder.elapsed) }
    private var isNearLimit: Bool { phase != .recording }

    var body: some View {
        let t = Strings.active
        ZStack(alignment: .bottom) {
            PnRole.dialogScrim
                .ignoresSafeArea()
                .accessibilityHidden(true)
            VStack(spacing: 16) {
                header
                DictationRing(
                    label: t.dictationPanelTitle(slot), elapsed: recorder.elapsed, phase: phase,
                    animates: !reduceMotion)
                DictationLevelMeter(levels: recorder.levels, isCalm: reduceMotion)
                VStack(spacing: 4) {
                    Button(t.dictationSend, action: send)
                        .buttonStyle(PrimaryButtonStyle())
                        .accessibilityIdentifier("dictation-send")
                    Button(action: erase) {
                        Text(t.dictationErase)
                            .font(.body.weight(.medium))
                            .foregroundStyle(PnColor.statusBad)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(t.dictationEraseA11y)
                    .accessibilityIdentifier("dictation-erase")
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 24)
            .padding(.bottom, 12)
            .background(PnColor.surfacePaper, in: RoundedRectangle(cornerRadius: 36, style: .continuous))
            .padding(.horizontal, 8)
            .padding(.bottom, 8)
            .accessibilityElement(children: .contain)
            .accessibilityAddTraits(.isModal)
        }
        .onChange(of: isNearLimit) { _, near in
            guard near, case .nearLimit(let remaining) = phase else { return }
            AccessibilityNotification.Announcement(t.dictationRemainingA11y(remaining)).post()
        }
    }

    private var header: some View {
        let t = Strings.active
        return VStack(spacing: 6) {
            HStack(spacing: 8) {
                Circle().fill(PnColor.statusBad).frame(width: 10, height: 10).accessibilityHidden(true)
                Text(t.dictationPanelTitle(slot))
                    .font(.headline)
                    .foregroundStyle(PnColor.inkDefault)
                    .accessibilityAddTraits(.isHeader)
            }
            Text(isNearLimit ? t.dictationHintLimit : t.dictationHint)
                .font(.subheadline)
                .foregroundStyle(isNearLimit ? PnColor.onSoftWarn : PnColor.inkSoft)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            // What the clip goes to, in short; its "i" opens the full notice while the recording goes on (website#229).
            RecognitionNoticeButton(showsShortLine: true)
        }
    }
}

/// The seconds recorded, in a ring that fills up to 60 s: "12 s / sur 60 s", then "52 s / encore 8 s" in amber.
private struct DictationRing: View {
    let label: String
    let elapsed: Double
    let phase: DictationPhase
    let animates: Bool

    var body: some View {
        let t = Strings.active
        let shown = DictationClock.shownSeconds(elapsed: elapsed)
        let limit = DictationClock.limitSeconds
        let isWarning = phase != .recording
        let progress = min(1, max(0, elapsed / Double(limit)))
        ZStack {
            Circle().stroke(PnColor.inkLine, lineWidth: 6)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(isWarning ? PnColor.statusWarn : PnColor.brandLeaf,
                        style: StrokeStyle(lineWidth: 6, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(animates ? .linear(duration: 0.1) : nil, value: progress)
            VStack(spacing: 2) {
                Text(t.dictationSeconds(shown))
                    .font(.system(size: 30, weight: .semibold).monospacedDigit())
                    .foregroundStyle(PnColor.inkDefault)
                Text(subtitle(shown: shown, limit: limit))
                    .font(.caption.weight(isWarning ? .semibold : .regular))
                    .foregroundStyle(isWarning ? PnColor.onSoftWarn : PnColor.inkSoft)
            }
        }
        .frame(width: 112, height: 112)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(t.dictationTimeA11y(shown, of: limit))
        .accessibilityIdentifier("dictation-ring")
    }

    private func subtitle(shown: Int, limit: Int) -> String {
        if case .nearLimit(let remaining) = phase { return Strings.active.dictationRemaining(remaining) }
        if phase == .limitReached { return Strings.active.dictationRemaining(0) }
        return Strings.active.dictationOfLimit(limit)
    }
}

/// The input level of the last moments, one bar each, newest on the right. With Reduce Motion, one still bar
/// that only fills to the current level instead of a moving trace. Decorative: hidden from VoiceOver.
private struct DictationLevelMeter: View {
    let levels: [Double]
    let isCalm: Bool

    var body: some View {
        Group {
            if isCalm {
                Capsule()
                    .fill(PnColor.inkLine)
                    .overlay(alignment: .leading) {
                        GeometryReader { geometry in
                            Capsule()
                                .fill(PnColor.brandLeaf)
                                .frame(width: geometry.size.width * (levels.last ?? 0))
                        }
                    }
                    .frame(width: 160, height: 6)
            } else {
                HStack(alignment: .center, spacing: 3) {
                    ForEach(Array(levels.enumerated()), id: \.offset) { _, level in
                        Capsule()
                            .fill(PnColor.brandLeaf)
                            .frame(width: 3, height: 4 + 24 * level)
                    }
                }
                .animation(.easeOut(duration: 0.1), value: levels)
            }
        }
        .frame(height: 28)
        .accessibilityHidden(true)
    }
}
