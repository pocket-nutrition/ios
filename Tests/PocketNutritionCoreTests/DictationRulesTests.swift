// SPDX-License-Identifier: MPL-2.0

import Testing

import PocketNutritionCore

/// The dictation panel's time rules and the 5 s cancel after stop (website#202). Same cases as Android's
/// `DictationTest`.
@Suite("dictation clock")
struct DictationClockTests {

    @Test("the ring shows whole seconds, the warning starts at 50 s and the clip stops at 60 s", arguments: [
        (-1.0, 0, DictationPhase.recording),
        (0, 0, .recording),
        (12.7, 12, .recording),
        (49.99, 49, .recording),
        (50, 50, .nearLimit(remaining: 10)),
        (52.4, 52, .nearLimit(remaining: 8)),
        (59.9, 59, .nearLimit(remaining: 1)),
        (60, 60, .limitReached),
        (61, 60, .limitReached),
    ])
    func phases(elapsed: Double, shown: Int, phase: DictationPhase) {
        #expect(DictationClock.shownSeconds(elapsed: elapsed) == shown)
        #expect(DictationClock.phase(elapsed: elapsed) == phase)
    }

    @Test("Effacer asks first from 10 s of recording", arguments: [
        (0.0, false), (9.9, false), (10, true), (45, true),
    ])
    func eraseConfirmation(elapsed: Double, asks: Bool) {
        #expect(DictationClock.erasingAsksFirst(elapsed: elapsed) == asks)
    }
}

@Suite("dictation send hold")
struct DictationSendHoldTests {

    @Test("a stopped clip is sent once the 5 s have passed, and Annuler then does nothing")
    func sentAfterWindow() {
        var hold = DictationSendHold()
        #expect(hold.hold("a", at: 0) == [])
        #expect(hold.tick(at: 4.9) == [])
        #expect(hold.tick(at: 5) == [.send("a")])
        #expect(hold.undo() == [])
        #expect(hold.held == nil)
    }

    @Test("Annuler within the 5 s erases the clip, which is then never sent")
    func undoErases() {
        var hold = DictationSendHold()
        _ = hold.hold("a", at: 0)
        #expect(hold.undo() == [.erase("a")])
        #expect(hold.tick(at: 5) == [])
    }

    @Test("going to the background or closing the screen sends the waiting clip at once")
    func flushSends() {
        var hold = DictationSendHold()
        _ = hold.hold("a", at: 0)
        #expect(hold.flush() == [.send("a")])
        #expect(hold.undo() == [])
        #expect(hold.flush() == [])
    }

    @Test("a second clip stopped within the 5 s sends the first, and waits its own 5 s")
    func secondClip() {
        var hold = DictationSendHold()
        _ = hold.hold("a", at: 0)
        #expect(hold.hold("b", at: 2) == [.send("a")])
        #expect(hold.tick(at: 5) == [])
        #expect(hold.tick(at: 7) == [.send("b")])
    }

    @Test("with nothing waiting, nothing happens")
    func nothingHeld() {
        var hold = DictationSendHold()
        #expect(hold.flush() == [])
        #expect(hold.undo() == [])
        #expect(hold.tick(at: 100) == [])
    }
}
