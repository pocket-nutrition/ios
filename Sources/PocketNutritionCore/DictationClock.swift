// SPDX-License-Identifier: MPL-2.0

/// Where a recording stands on the dictation panel's ring (website#202): 60 s at most, a warning from 50 s.
public enum DictationPhase: Equatable, Sendable {
    /// Before 50 s: "sur 60 s" under the seconds, the usual hint.
    case recording
    /// From 50 s: the ring and "encore N s" turn amber, and the hint says the clip stops and sends at 60 s.
    case nearLimit(remaining: Int)
    /// 60 s: the clip stops and goes the way of "Arrêter et envoyer".
    case limitReached
}

/// The dictation panel's time rules. Same constants and cases as Android's `DictationClock`.
public enum DictationClock {
    public static let limitSeconds = 60
    public static let warningFromSeconds = 50
    /// "Effacer" asks once before erasing a recording this long or longer; a shorter one goes at once.
    public static let confirmEraseFromSeconds = 10

    /// The whole seconds the ring shows, from 0 to 60.
    public static func shownSeconds(elapsed: Double) -> Int {
        guard elapsed.isFinite, elapsed > 0 else { return 0 }
        return min(Int(elapsed.rounded(.down)), limitSeconds)
    }

    public static func phase(elapsed: Double) -> DictationPhase {
        if elapsed >= Double(limitSeconds) { return .limitReached }
        let shown = shownSeconds(elapsed: elapsed)
        return shown >= warningFromSeconds ? .nearLimit(remaining: limitSeconds - shown) : .recording
    }

    public static func erasingAsksFirst(elapsed: Double) -> Bool {
        elapsed >= Double(confirmEraseFromSeconds)
    }
}
