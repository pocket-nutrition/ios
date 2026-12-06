// SPDX-License-Identifier: MPL-2.0

/// Where a dictation or meal photo stands, as its row's title under a slot says it: the row is about the
/// processing, never a meal ("Dictée en cours d’analyse · 12:40"). Same rule as Android's `captureRowStage`.
public enum CaptureRowStage: Equatable, Sendable {
    /// Waiting to be sent, sent, or being recognised.
    case analysing
    /// The result is in and can be opened.
    case analysed
    /// The analysis failed, whether or not it can be sent again.
    case failed
}

public extension RecognitionEntry {
    var rowStage: CaptureRowStage {
        switch state {
        case .pendingUpload, .processing: .analysing
        case .ready: .analysed
        case .needsRetry, .unrecoverable: .failed
        }
    }
}
