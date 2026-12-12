// SPDX-License-Identifier: MPL-2.0

import Foundation

// A recognition server's own messages and its server card, from `GET {server}/notices`. Everything here is
// decided without a network so Linux CI covers it; the request itself lives in the app target. Same rules
// as Android.
//
// Whoever runs the server writes this text, so the app treats it as untrusted: plain text only, cut to a
// bounded length even when a server ignores its own limits, and only https links, which the app never opens
// without asking first. A server that answers anything unexpected simply has nothing to say: there is no
// error state for this feature.

/// How long the app waits before reading a server's messages again on its own (when the add screen opens).
/// Adding or turning on a server reads them at once, whatever this says.
public let serverNoticesRefreshInterval: TimeInterval = 24 * 60 * 60

/// A larger answer is not read: the official server's whole payload is a few kilobytes.
public let serverNoticesMaxResponseBytes = 64 * 1024

/// The longest text the app shows from a server, in characters. The official server serves far less
/// (title, name and operator 80; body and description 600) and these leave room for a server configured
/// otherwise, but a server run by someone else may ignore any limit, and the card must stay a card.
public enum ServerTextLimit {
    public static let title = 200
    public static let body = 2000
    public static let name = 200
    public static let operatorName = 200
    public static let description = 1000
    public static let version = 50
    public static let date = 50
    public static let url = 2048
}

/// The most messages kept from one answer: the highest ids, which are the ones that can still be shown.
public let serverNoticesMaxKept = 50

/// One message from the server. `id` grows with each new message, which is what "seen" is measured on.
public struct ServerNotice: Codable, Equatable, Sendable {
    public let id: Int
    /// `YYYY-MM-DD` as the server sent it; not shown.
    public let date: String?
    public let title: String
    public let body: String
    /// The "En savoir plus" target: https only, otherwise absent.
    public let url: URL?

    public init(id: Int, date: String? = nil, title: String, body: String, url: URL? = nil) {
        self.id = id
        self.date = date
        self.title = title
        self.body = body
        self.url = url
    }
}

/// How the server describes itself in Settings › Servers › Photo and voice recognition. Every field is
/// optional; a missing one drops its line.
public struct ServerCard: Codable, Equatable, Sendable {
    public let name: String?
    public let operatorName: String?
    public let description: String?
    /// https only, otherwise absent.
    public let privacyURL: URL?
    public let version: String?

    public init(
        name: String? = nil, operatorName: String? = nil, description: String? = nil, privacyURL: URL? = nil,
        version: String? = nil
    ) {
        self.name = name
        self.operatorName = operatorName
        self.description = description
        self.privacyURL = privacyURL
        self.version = version
    }

    /// A card with nothing usable in it is no card: the whole "About this server" block is left out.
    public var isEmpty: Bool {
        name == nil && operatorName == nil && description == nil && privacyURL == nil && version == nil
    }
}

/// One server's answer, already cleaned.
public struct ServerNotices: Codable, Equatable, Sendable {
    public let server: ServerCard?
    public let notices: [ServerNotice]

    public init(server: ServerCard? = nil, notices: [ServerNotice] = []) {
        self.server = server
        self.notices = notices
    }
}

/// What the phone keeps for one server address, so the card and Settings show without a network call.
public struct ServerNoticesCache: Codable, Equatable, Sendable {
    public let content: ServerNotices
    /// The answer's `ETag`, sent back as `If-None-Match` next time, in the same language only.
    public let etag: String?
    /// The language the answer was asked in (`Accept-Language`): the server translates its text.
    public let language: String

    public init(content: ServerNotices, etag: String?, language: String) {
        self.content = content
        self.etag = etag
        self.language = language
    }
}

// MARK: - Reading the answer

/// The answer's JSON, cleaned, or nil when it is not a JSON object at all. Unknown fields are ignored, a
/// notice without a usable id (a non-negative integer), title or body is skipped, a bad link only loses the
/// link, and only the `serverNoticesMaxKept` highest ids are kept.
public func parseServerNotices(_ data: Data) -> ServerNotices? {
    guard data.count <= serverNoticesMaxResponseBytes,
          let wire = try? JSONDecoder().decode(WireAnswer.self, from: data)
    else { return nil }
    let card = wire.server.map {
        ServerCard(
            name: serverPlainText($0.name, limit: ServerTextLimit.name),
            operatorName: serverPlainText($0.operatorName, limit: ServerTextLimit.operatorName),
            description: serverPlainText($0.description, limit: ServerTextLimit.description),
            privacyURL: serverHTTPSURL($0.privacyURL),
            version: serverPlainText($0.version, limit: ServerTextLimit.version))
    }
    let notices = (wire.notices ?? []).compactMap { raw -> ServerNotice? in
        guard let id = raw.id, id >= 0,
              let title = serverPlainText(raw.title, limit: ServerTextLimit.title),
              let body = serverPlainText(raw.body, limit: ServerTextLimit.body)
        else { return nil }
        return ServerNotice(
            id: id, date: serverPlainText(raw.date, limit: ServerTextLimit.date), title: title, body: body,
            url: serverHTTPSURL(raw.url))
    }
    let kept = notices.sorted { $0.id > $1.id }.prefix(serverNoticesMaxKept).sorted { $0.id < $1.id }
    return ServerNotices(server: card?.isEmpty == false ? card : nil, notices: kept)
}

/// Text from the server as the app shows it: trimmed, without control characters (line breaks kept), and
/// cut with "…" past `limit` characters. Empty or absent text is nil.
public func serverPlainText(_ raw: String?, limit: Int) -> String? {
    guard let raw else { return nil }
    let kept = String(String.UnicodeScalarView(raw.unicodeScalars.filter {
        $0 == "\n" || !CharacterSet.controlCharacters.contains($0)
    }))
    let text = kept.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !text.isEmpty else { return nil }
    guard text.count > limit, limit > 1 else { return text }
    return text.prefix(limit - 1).trimmingCharacters(in: .whitespacesAndNewlines) + "…"
}

/// A link from the server, if the app may offer it: https, a host, no credentials, no whitespace, and of
/// a sane length. Anything else is dropped rather than shown.
public func serverHTTPSURL(_ raw: String?) -> URL? {
    guard let raw else { return nil }
    let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !text.isEmpty, text.count <= ServerTextLimit.url,
          !text.unicodeScalars.contains(where: { CharacterSet.whitespacesAndNewlines.contains($0) }),
          let components = URLComponents(string: text),
          components.scheme?.lowercased() == "https",
          let host = components.host, !host.isEmpty,
          components.user == nil, components.password == nil
    else { return nil }
    return components.url
}

// MARK: - The request and its outcome

/// `{base}/notices`.
public func serverNoticesURL(base: URL) -> URL? {
    recognitionURL(base: base, segments: ["notices"], query: [])
}

/// What one request taught the app.
public enum ServerNoticesFetchOutcome: Equatable, Sendable {
    /// 200 with a readable answer.
    case fresh(ServerNotices, etag: String?)
    /// 304: what the phone keeps is still current.
    case notModified
    /// No route (404), any other status, an unreadable body, or no answer at all: nothing to show.
    case nothing
}

/// `statusCode` is nil when no answer came back.
public func serverNoticesFetchOutcome(statusCode: Int?, body: Data?, etag: String?) -> ServerNoticesFetchOutcome {
    guard let statusCode else { return .nothing }
    if statusCode == 304 { return .notModified }
    guard statusCode == 200, let body, let parsed = parseServerNotices(body) else { return .nothing }
    let tag = etag?.trimmingCharacters(in: .whitespaces)
    return .fresh(parsed, etag: tag?.isEmpty == false ? tag : nil)
}

/// What the phone keeps after a request asked in `language`. Any failure clears it: card, messages and
/// ETag (the seen id is kept apart and survives), so nothing stale is shown for a server that stopped
/// answering. A 304 keeps what was kept.
public func updatedServerNoticesCache(
    _ current: ServerNoticesCache?, after outcome: ServerNoticesFetchOutcome, language: String
) -> ServerNoticesCache? {
    switch outcome {
    case .fresh(let content, let etag): ServerNoticesCache(content: content, etag: etag, language: language)
    case .notModified: current
    case .nothing: nil
    }
}

/// The `If-None-Match` to send: the kept ETag, only when it was given for the same language. After a
/// language change the server's text must come back whole, in the new language.
public func serverNoticesIfNoneMatch(_ current: ServerNoticesCache?, language: String) -> String? {
    guard let current, current.language == language else { return nil }
    return current.etag
}

/// Whether the add screen should read the messages again: never read, read at least the interval ago, read
/// in another language than the app's now, or a clock that went backwards (the last read looks like it is
/// in the future). Every attempt counts, answered or not.
public func isServerNoticesFetchDue(
    lastAttempt: Date?, lastLanguage: String?, language: String, now: Date,
    interval: TimeInterval = serverNoticesRefreshInterval
) -> Bool {
    guard let lastAttempt, lastLanguage == language else { return true }
    let elapsed = now.timeIntervalSince(lastAttempt)
    return elapsed < 0 || elapsed >= interval
}

// MARK: - Seen state and what to show

/// The message the card shows: the most recent one (highest id; the date is not used) above the highest id
/// seen, if any. Nothing seen yet shows the highest id, 0 included.
public func serverNoticeToShow(_ notices: [ServerNotice], seenId: Int?) -> ServerNotice? {
    let unseen = seenId.map { seen in notices.filter { $0.id > seen } } ?? notices
    return unseen.max { $0.id < $1.id }
}

/// The highest id seen after "J'ai compris" on `notice`. It covers every lower id too, and never goes back
/// down, even if the server renumbers.
public func serverNoticeSeenId(afterDismissing notice: ServerNotice, previous: Int?) -> Int {
    max(previous ?? notice.id, notice.id)
}

/// What the phone files a server's messages and seen state under: its address, trimmed and without a
/// trailing slash, so "https://x.org/" and "https://x.org" are one server.
public func serverNoticesKey(base: URL) -> String {
    var key = base.absoluteString.trimmingCharacters(in: .whitespacesAndNewlines)
    while key.hasSuffix("/") { key.removeLast() }
    return key
}

/// The name the app gives a server in "Message de {server}" and in the link confirmation: the host of the
/// address the person set, never a name the server gives itself, so a server cannot pass for another.
public func serverDisplayHost(base: URL) -> String {
    URLComponents(url: base, resolvingAgainstBaseURL: false)?.host?.lowercased() ?? base.absoluteString
}

// MARK: - Wire format

/// Every field optional and read leniently: a field of the wrong type is as good as absent.
private struct WireAnswer: Decodable {
    let server: WireServer?
    let notices: [WireNotice]?

    private enum CodingKeys: String, CodingKey { case server, notices }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        server = try? container.decodeIfPresent(WireServer.self, forKey: .server)
        notices = try? container.decodeIfPresent([WireNotice].self, forKey: .notices)
    }
}

private struct WireServer: Decodable {
    let name: String?
    let operatorName: String?
    let description: String?
    let privacyURL: String?
    let version: String?

    private enum CodingKeys: String, CodingKey {
        case name, description, version
        case operatorName = "operator"
        case privacyURL = "privacy_url"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        name = try? container.decodeIfPresent(String.self, forKey: .name)
        operatorName = try? container.decodeIfPresent(String.self, forKey: .operatorName)
        description = try? container.decodeIfPresent(String.self, forKey: .description)
        privacyURL = try? container.decodeIfPresent(String.self, forKey: .privacyURL)
        version = try? container.decodeIfPresent(String.self, forKey: .version)
    }
}

private struct WireNotice: Decodable {
    let id: Int?
    let date: String?
    let title: String?
    let body: String?
    let url: String?

    private enum CodingKeys: String, CodingKey { case id, date, title, body, url }

    init(from decoder: Decoder) throws {
        // A notice that is not even an object decodes as an empty one, and is then skipped.
        guard let container = try? decoder.container(keyedBy: CodingKeys.self) else {
            id = nil; date = nil; title = nil; body = nil; url = nil
            return
        }
        id = try? container.decodeIfPresent(Int.self, forKey: .id)
        date = try? container.decodeIfPresent(String.self, forKey: .date)
        title = try? container.decodeIfPresent(String.self, forKey: .title)
        body = try? container.decodeIfPresent(String.self, forKey: .body)
        url = try? container.decodeIfPresent(String.self, forKey: .url)
    }
}
