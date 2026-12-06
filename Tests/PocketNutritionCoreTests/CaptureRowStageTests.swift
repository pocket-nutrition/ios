// SPDX-License-Identifier: MPL-2.0

import Testing

import PocketNutritionCore

/// The title of a capture row under its slot: the processing's stage, never "Repas en cours". Same cases as
/// Android's `CaptureRowStageTest`.
@Suite("capture row stage")
struct CaptureRowStageTests {

    private func entry(_ state: RecognitionEntryState) -> RecognitionEntry {
        var e = RecognitionEntry(localId: "L", createdAt: 0, audioFile: "a.m4a")
        e.state = state
        return e
    }

    @Test("waiting to be sent and being recognised both read as being analysed")
    func analysing() {
        #expect(entry(.pendingUpload).rowStage == .analysing)
        #expect(entry(.processing).rowStage == .analysing)
    }

    @Test("a result that is in reads as analysed")
    func analysed() {
        #expect(entry(.ready).rowStage == .analysed)
    }

    @Test("a failure reads as failed, whether or not it can be sent again")
    func failed() {
        #expect(entry(.needsRetry).rowStage == .failed)
        #expect(entry(.unrecoverable).rowStage == .failed)
    }
}
