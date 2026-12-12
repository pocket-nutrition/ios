// SPDX-License-Identifier: MPL-2.0

import Foundation
import Testing

@testable import PocketNutritionCore

/// A recognition server's messages and card: reading the answer, which message the card shows, what
/// "J'ai compris" keeps, when to read again. Android asserts the same cases.
@Suite("server notices")
struct ServerNoticesTests {

    private func parse(_ text: String) -> ServerNotices? { parseServerNotices(Data(text.utf8)) }

    private func notice(_ id: Int) -> ServerNotice { ServerNotice(id: id, title: "T\(id)", body: "B\(id)") }

    // MARK: Reading

    @Test("a full answer is read, unknown fields ignored")
    func readsFullAnswer() throws {
        let answer = try #require(parse(#"""
        {"server": {"name": "Pocket Nutrition", "operator": "Le projet", "description": "Expérimental.",
                    "privacy_url": "https://pocketnutrition.org/privacy", "version": "2026.12.3", "extra": 1},
         "notices": [{"id": 3, "date": "2026-12-11", "title": "Titre", "body": "Corps",
                      "url": "https://pocketnutrition.org/docs", "color": "red"}],
         "future": true}
        """#))
        #expect(answer.server == ServerCard(
            name: "Pocket Nutrition", operatorName: "Le projet", description: "Expérimental.",
            privacyURL: URL(string: "https://pocketnutrition.org/privacy"), version: "2026.12.3"))
        #expect(answer.notices == [ServerNotice(
            id: 3, date: "2026-12-11", title: "Titre", body: "Corps",
            url: URL(string: "https://pocketnutrition.org/docs"))])
    }

    @Test("every server field is optional; a card with nothing usable is no card")
    func optionalCard() throws {
        #expect(try #require(parse(#"{"notices": []}"#)).server == nil)
        #expect(try #require(parse(#"{"server": {}, "notices": []}"#)).server == nil)
        #expect(try #require(parse(#"{"server": {"name": "  ", "privacy_url": "http://x.org"}}"#)).server == nil)
        let card = try #require(parse(#"{"server": {"version": "1.0"}}"#)?.server)
        #expect(card == ServerCard(version: "1.0"))
    }

    @Test("a notice without a usable id, title or body is skipped, the others kept")
    func skipsBadNotices() throws {
        let answer = try #require(parse(#"""
        {"notices": [{"id": 1, "title": "ok", "body": "ok"},
                     {"id": "2", "title": "t", "body": "b"},
                     {"id": -1, "title": "t", "body": "b"},
                     {"id": 0, "title": "zero", "body": "b"},
                     {"id": 4, "title": "", "body": "b"},
                     {"id": 5, "title": "t"},
                     {"id": 8, "title": "t", "body": "  "},
                     {"id": 6.5, "title": "t", "body": "b"},
                     "not an object",
                     {"id": 7, "title": "t", "body": "b", "url": 12}]}
        """#))
        #expect(answer.notices.map(\.id) == [0, 1, 7])
        #expect(answer.notices.last?.url == nil)
    }

    @Test("anything that is not a JSON object is nothing", arguments: ["", "not json", "[]", "42", "null"])
    func rejectsNonObjects(text: String) {
        #expect(parse(text) == nil)
    }

    @Test("a missing or malformed notices list is no messages")
    func toleratesMissingList() throws {
        #expect(try #require(parse(#"{}"#)).notices.isEmpty)
        #expect(try #require(parse(#"{"notices": "soon"}"#)).notices.isEmpty)
    }

    @Test("an answer over the size cap is not read")
    func sizeCap() {
        let padding = String(repeating: " ", count: serverNoticesMaxResponseBytes)
        #expect(parse(#"{"notices": []}"# + padding) == nil)
    }

    // MARK: Plain text and links

    @Test("text is trimmed, control characters dropped, line breaks kept")
    func plainText() {
        #expect(serverPlainText("  a\u{0007}b\nc\t ", limit: 100) == "ab\nc")
        #expect(serverPlainText(" \n ", limit: 100) == nil)
        #expect(serverPlainText(nil, limit: 100) == nil)
    }

    @Test("text past its limit is cut with an ellipsis, never longer than the limit")
    func truncates() throws {
        let long = String(repeating: "a", count: ServerTextLimit.title + 20)
        let cut = try #require(serverPlainText(long, limit: ServerTextLimit.title))
        #expect(cut.count == ServerTextLimit.title)
        #expect(cut.hasSuffix("…"))
        let exact = String(repeating: "a", count: ServerTextLimit.title)
        #expect(serverPlainText(exact, limit: ServerTextLimit.title) == exact)
    }

    @Test("the defensive limits are the ones Android uses")
    func limits() {
        #expect(ServerTextLimit.title == 200)
        #expect(ServerTextLimit.body == 2000)
        #expect(ServerTextLimit.name == 200)
        #expect(ServerTextLimit.operatorName == 200)
        #expect(ServerTextLimit.description == 1000)
        #expect(ServerTextLimit.version == 50)
        #expect(ServerTextLimit.date == 50)
        #expect(ServerTextLimit.url == 2048)
        #expect(serverNoticesMaxKept == 50)
    }

    @Test("only the highest ids are kept")
    func keepsHighestIds() throws {
        let items = (1...60).map { #"{"id": \#($0), "title": "t", "body": "b"}"# }.joined(separator: ",")
        let answer = try #require(parse(#"{"notices": [\#(items)]}"#))
        #expect(answer.notices.map(\.id) == Array(11...60))
    }

    @Test("only https links with a host and no credentials are kept", arguments: [
        ("https://pocketnutrition.org/docs", true),
        (" https://pocketnutrition.org/docs ", true),
        ("HTTPS://pocketnutrition.org", true),
        ("http://pocketnutrition.org", false),
        ("javascript:alert(1)", false),
        ("https://", false),
        ("https://user:pw@pocketnutrition.org", false),
        ("https://pocket nutrition.org", false),
        ("pocketnutrition.org", false),
        ("", false),
    ])
    func httpsOnly(raw: String, kept: Bool) {
        #expect((serverHTTPSURL(raw) != nil) == kept)
    }

    @Test("an overlong link is dropped")
    func overlongLink() {
        let long = "https://x.org/" + String(repeating: "a", count: ServerTextLimit.url)
        #expect(serverHTTPSURL(long) == nil)
    }

    // MARK: Outcome and cache

    @Test("the request's outcome")
    func outcome() {
        let body = Data(#"{"notices": [{"id": 1, "title": "t", "body": "b"}]}"#.utf8)
        #expect(serverNoticesFetchOutcome(statusCode: nil, body: nil, etag: nil) == .nothing)
        #expect(serverNoticesFetchOutcome(statusCode: 304, body: nil, etag: nil) == .notModified)
        #expect(serverNoticesFetchOutcome(statusCode: 200, body: body, etag: #""abc""#)
            == .fresh(ServerNotices(notices: [ServerNotice(id: 1, title: "t", body: "b")]), etag: #""abc""#))
        #expect(serverNoticesFetchOutcome(statusCode: 200, body: body, etag: "  ")
            == .fresh(ServerNotices(notices: [ServerNotice(id: 1, title: "t", body: "b")]), etag: nil))
        #expect(serverNoticesFetchOutcome(statusCode: 404, body: body, etag: nil) == .nothing)
        #expect(serverNoticesFetchOutcome(statusCode: 500, body: nil, etag: nil) == .nothing)
        #expect(serverNoticesFetchOutcome(statusCode: 200, body: Data("<html>".utf8), etag: nil) == .nothing)
        #expect(serverNoticesFetchOutcome(statusCode: 200, body: nil, etag: nil) == .nothing)
    }

    @Test("what the phone keeps after each outcome: any failure clears it")
    func cacheUpdates() {
        let kept = ServerNoticesCache(content: ServerNotices(notices: [notice(1)]), etag: "\"a\"", language: "fr")
        let newer = ServerNotices(notices: [notice(2)])
        #expect(updatedServerNoticesCache(kept, after: .fresh(newer, etag: "\"b\""), language: "en")
            == ServerNoticesCache(content: newer, etag: "\"b\"", language: "en"))
        #expect(updatedServerNoticesCache(kept, after: .notModified, language: "fr") == kept)
        #expect(updatedServerNoticesCache(kept, after: .nothing, language: "fr") == nil)
        #expect(updatedServerNoticesCache(nil, after: .notModified, language: "fr") == nil)
    }

    @Test("the ETag goes back only in the language it was given for")
    func ifNoneMatch() {
        let kept = ServerNoticesCache(content: ServerNotices(), etag: "\"a\"", language: "fr")
        #expect(serverNoticesIfNoneMatch(kept, language: "fr") == "\"a\"")
        #expect(serverNoticesIfNoneMatch(kept, language: "en") == nil)
        #expect(serverNoticesIfNoneMatch(nil, language: "fr") == nil)
    }

    @Test("a cache survives a round trip through JSON")
    func cacheCodable() throws {
        let cache = ServerNoticesCache(
            content: ServerNotices(
                server: ServerCard(name: "n", privacyURL: URL(string: "https://x.org/p")),
                notices: [ServerNotice(id: 2, date: "2026-12-11", title: "t", body: "b", url: URL(string: "https://x.org"))]),
            etag: "\"e\"", language: "fr")
        let data = try JSONEncoder().encode(cache)
        #expect(try JSONDecoder().decode(ServerNoticesCache.self, from: data) == cache)
    }

    // MARK: When to read

    @Test("reading again is due after the interval, never before")
    func fetchDue() {
        let now = Date(timeIntervalSince1970: 1_000_000)
        func due(_ last: Date?, _ lastLanguage: String? = "fr") -> Bool {
            isServerNoticesFetchDue(lastAttempt: last, lastLanguage: lastLanguage, language: "fr", now: now)
        }
        #expect(due(nil))
        #expect(!due(now))
        #expect(!due(now.addingTimeInterval(-serverNoticesRefreshInterval + 1)))
        #expect(due(now.addingTimeInterval(-serverNoticesRefreshInterval)))
        // A clock set back must not silence the server for good.
        #expect(due(now.addingTimeInterval(60)))
        // The app's language changed since the last read: the server's text must come in the new one.
        #expect(due(now, "en"))
        #expect(due(now, nil))
    }

    @Test("the interval is one day")
    func interval() {
        #expect(serverNoticesRefreshInterval == 86_400)
    }

    // MARK: What to show

    @Test("the card shows the most recent message above the highest id seen")
    func toShow() {
        let notices = [notice(2), notice(5), notice(3)]
        #expect(serverNoticeToShow(notices, seenId: nil)?.id == 5)
        #expect(serverNoticeToShow(notices, seenId: 3)?.id == 5)
        #expect(serverNoticeToShow(notices, seenId: 5) == nil)
        #expect(serverNoticeToShow(notices, seenId: 9) == nil)
        #expect(serverNoticeToShow([], seenId: nil) == nil)
        #expect(serverNoticeToShow([notice(0)], seenId: nil)?.id == 0)
        #expect(serverNoticeToShow([notice(0)], seenId: 0) == nil)
    }

    @Test("J'ai compris covers every lower id and never goes back down")
    func dismiss() {
        #expect(serverNoticeSeenId(afterDismissing: notice(5), previous: nil) == 5)
        #expect(serverNoticeSeenId(afterDismissing: notice(5), previous: 3) == 5)
        #expect(serverNoticeSeenId(afterDismissing: notice(2), previous: 7) == 7)
        #expect(serverNoticeSeenId(afterDismissing: notice(0), previous: nil) == 0)
        let seen = serverNoticeSeenId(afterDismissing: notice(5), previous: nil)
        #expect(serverNoticeToShow([notice(2), notice(5)], seenId: seen) == nil)
        #expect(serverNoticeToShow([notice(2), notice(5), notice(6)], seenId: seen)?.id == 6)
    }

    // MARK: Addresses

    @Test("the notices URL sits under the server address")
    func url() throws {
        #expect(serverNoticesURL(base: try #require(URL(string: "https://r.example.org")))?.absoluteString
            == "https://r.example.org/notices")
        #expect(serverNoticesURL(base: try #require(URL(string: "https://r.example.org/api/")))?.absoluteString
            == "https://r.example.org/api/notices")
    }

    @Test("one server typed two ways is one key")
    func key() throws {
        let a = serverNoticesKey(base: try #require(URL(string: "https://recognition.example.org/")))
        let b = serverNoticesKey(base: try #require(URL(string: "https://recognition.example.org")))
        let other = serverNoticesKey(base: try #require(URL(string: "https://recognition.example.org:8443")))
        #expect(a == b)
        #expect(a != other)
    }

    @Test("the server is named by the host of its address")
    func host() throws {
        #expect(serverDisplayHost(base: try #require(URL(string: "https://Recognition.PocketNutrition.org/x")))
            == "recognition.pocketnutrition.org")
        #expect(serverDisplayHost(base: try #require(URL(string: "https://reco.example.org:8443")))
            == "reco.example.org")
    }
}
