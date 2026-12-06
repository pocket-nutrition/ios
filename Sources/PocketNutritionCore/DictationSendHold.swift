// SPDX-License-Identifier: MPL-2.0

/// What to do with a stopped dictation clip.
public enum DictationHoldAction: Equatable, Sendable {
    /// Upload it now.
    case send(String)
    /// Delete it from the phone: nothing was sent.
    case erase(String)
}

/// Cancel after stop (website#202): a stopped clip waits 5 s behind "Dictée envoyée · Annuler" before it is
/// uploaded, so "Annuler" deletes a clip that never left the phone. The snackbar shows exactly while `held` is
/// set. Same cases as Android's `DictationSendHold`.
///
/// Times are seconds on any monotonic clock; the caller passes them in, so the rules stay testable.
public struct DictationSendHold: Equatable, Sendable {
    public static let windowSeconds: Double = 5

    /// The clip waiting for the window to close.
    public private(set) var held: String?
    private var since: Double = 0

    public init() {}

    /// A clip was stopped: it waits from `now`. A clip still waiting is sent first.
    public mutating func hold(_ clipId: String, at now: Double) -> [DictationHoldAction] {
        let previous = flush()
        held = clipId
        since = now
        return previous
    }

    /// "Annuler": the waiting clip is erased.
    public mutating func undo() -> [DictationHoldAction] {
        guard let clipId = held else { return [] }
        held = nil
        return [.erase(clipId)]
    }

    /// The window's timer: once 5 s have passed, the waiting clip is sent.
    public mutating func tick(at now: Double) -> [DictationHoldAction] {
        guard held != nil, now - since >= Self.windowSeconds else { return [] }
        return flush()
    }

    /// The app goes to the background or the screen closes: the waiting clip is sent at once.
    public mutating func flush() -> [DictationHoldAction] {
        guard let clipId = held else { return [] }
        held = nil
        return [.send(clipId)]
    }
}
