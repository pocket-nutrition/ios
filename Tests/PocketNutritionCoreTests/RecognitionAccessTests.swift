// SPDX-License-Identifier: MPL-2.0

import Foundation
import Testing

@testable import PocketNutritionCore

/// The recognition server's allow-list (website#232): when the app holds back a capture, and how a refused
/// upload ends. Android asserts the same cases.
@Suite("recognition access")
struct RecognitionAccessTests {

    private func json(_ text: String) -> Data { Data(text.utf8) }

    @Test("only a 200 that says allowed false closes")
    func closesOnlyOnAPlainNo() {
        #expect(recognitionAccess(statusCode: 200, body: json(#"{"allowed": false}"#)) == .closed)
        #expect(recognitionAccess(statusCode: 200, body: json(#"{"allowed": true}"#)) == .allowed)
    }

    @Test("anything else lets the capture go ahead", arguments: [
        (Int?.none, #"{"allowed": false}"#),
        (404, #"{"detail": "Not Found"}"#),
        (405, ""),
        (401, #"{"allowed": false}"#),
        (429, #"{"detail": "too many checks, retry later"}"#),
        (503, ""),
        (200, "not json"),
        (200, #"{"allowed": "false"}"#),
        (200, #"{}"#),
    ])
    func goesAheadOtherwise(status: Int?, body: String) {
        #expect(recognitionAccess(statusCode: status, body: Data(body.utf8)) == .allowed)
        #expect(recognitionAccess(statusCode: status, body: nil) == .allowed)
    }

    @Test("an upload refusal is a 403 with the stable code, nothing else")
    func refusal() {
        let refused = json(#"{"detail": "recognition is not open to this account", "code": "account_not_allowed"}"#)
        #expect(isRecognitionAccountRefusal(statusCode: 403, body: refused))
        #expect(!isRecognitionAccountRefusal(statusCode: 401, body: refused))
        #expect(!isRecognitionAccountRefusal(statusCode: 403, body: json(#"{"detail": "Forbidden"}"#)))
        #expect(!isRecognitionAccountRefusal(statusCode: 403, body: json("<html>Forbidden</html>")))
        #expect(!isRecognitionAccountRefusal(statusCode: 403, body: nil))
    }

    @Test("a refused upload ends the entry for good and lets its recording go")
    func refusedEntryEnds() {
        let entry = RecognitionEntry(localId: "a", createdAt: 0, audioFile: "a.m4a")
            .applying(.uploadFailed(.accountNotAllowed, message: "recognition is not open to this account"))
        #expect(entry.state == .unrecoverable)
        #expect(entry.endReason == .notAllowed)
        #expect(entry.audioFile == nil)
        #expect(entry.error == nil)
        #expect(entry.rowStage == .failed)
        for trigger in [UploadTrigger.backoff, .screenOpen, .manual] {
            #expect(!entry.isEligibleForUpload(trigger: trigger))
        }
    }

    @Test("a refusal on a retried capture ends it the same way")
    func refusedRetryEnds() {
        var entry = RecognitionEntry(localId: "a", createdAt: 0, audioFile: "a.jpg")
        entry.state = .needsRetry
        let ended = entry.applying(.uploadFailed(.accountNotAllowed, message: nil))
        #expect(ended.state == .unrecoverable && ended.endReason == .notAllowed && ended.audioFile == nil)
    }

    @Test("the access URL keeps the base path and carries the vault address")
    func accessURL() throws {
        let base = try #require(URL(string: "https://recognition.example/api/"))
        let url = try #require(recognitionAccessURL(base: base, vaultURL: "https://vault.example"))
        let components = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false))
        #expect(components.path == "/api/access")
        #expect(components.queryItems == [URLQueryItem(name: "vault_url", value: "https://vault.example")])
    }
}
