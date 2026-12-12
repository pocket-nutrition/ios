// SPDX-License-Identifier: MPL-2.0

import Foundation
import Observation
import PocketNutritionCore

/// The recognition server's messages and card, kept on the phone per server address. Same rules as Android;
/// every decision is in `PocketNutritionCore/ServerNotices.swift`, this only stores and fetches.
///
/// Read when a server is saved in Settings or a vault is linked (`refresh`), then at most once per
/// `serverNoticesRefreshInterval` from the add screen (`refreshIfDue`). Never at launch: nothing here runs
/// until one of those calls it.
///
/// Kept in one small file in Application Support, excluded from backups: it names the servers the person
/// used, which has no business in a cloud backup and is rebuilt by the next read anyway.
///
/// A singleton read straight from view bodies, like `LanguageSettings`: Observation tracks `records`, so a
/// fetch or a dismissal redraws whatever shows the result.
@MainActor
@Observable
final class ServerNoticeStore {

    static let shared = ServerNoticeStore()

    /// What the phone keeps for one server address.
    struct Record: Codable, Equatable {
        var cache: ServerNoticesCache?
        /// The highest message id dismissed with "J'ai compris". Survives a failed read.
        var seenId: Int?
        var lastAttempt: Date?
        var lastLanguage: String?
    }

    private(set) var records: [String: Record]
    @ObservationIgnored private var inFlight: Set<String> = []
    @ObservationIgnored private let fileURL: URL?
    @ObservationIgnored private let client: ServerNoticesClient

    init(fileURL: URL? = ServerNoticeStore.defaultFileURL, client: ServerNoticesClient = ServerNoticesClient()) {
        self.fileURL = fileURL
        self.client = client
        records = fileURL.flatMap { try? Data(contentsOf: $0) }
            .flatMap { try? JSONDecoder().decode([String: Record].self, from: $0) } ?? [:]
    }

    // MARK: - What the screens show

    /// The message for the add screen's card, and the host that names its server, if there is one to show.
    var noticeToShow: (notice: ServerNotice, host: String)? {
        let base = RecognitionSettings.baseURL
        guard let record = records[serverNoticesKey(base: base)], let cache = record.cache,
              let notice = serverNoticeToShow(cache.content.notices, seenId: record.seenId)
        else { return nil }
        return (notice, serverDisplayHost(base: base))
    }

    /// The server card for Settings › Serveurs › Reconnaissance photo et voix, for the server in use.
    var card: ServerCard? {
        records[serverNoticesKey(base: RecognitionSettings.baseURL)]?.cache?.content.server
    }

    /// "J'ai compris": this message and every older one are seen, for this server only.
    func dismiss(_ notice: ServerNotice) {
        let key = serverNoticesKey(base: RecognitionSettings.baseURL)
        var record = records[key] ?? Record()
        record.seenId = serverNoticeSeenId(afterDismissing: notice, previous: record.seenId)
        save(record, key: key)
    }

    // MARK: - Reading the server

    /// A server was saved, or a vault linked: read the server in use now.
    func refresh() async {
        await fetch(base: RecognitionSettings.baseURL)
    }

    /// The add screen opened with recognition in use: read the server if the last read is old enough, or was
    /// made in another language.
    func refreshIfDue(now: Date = Date()) async {
        let base = RecognitionSettings.baseURL
        let record = records[serverNoticesKey(base: base)]
        guard isServerNoticesFetchDue(
            lastAttempt: record?.lastAttempt, lastLanguage: record?.lastLanguage,
            language: LanguageSettings.shared.effective, now: now)
        else { return }
        await fetch(base: base)
    }

    private func fetch(base: URL) async {
        let key = serverNoticesKey(base: base)
        guard !inFlight.contains(key) else { return }
        inFlight.insert(key)
        defer { inFlight.remove(key) }
        let language = LanguageSettings.shared.effective
        var record = records[key] ?? Record()
        // Every attempt counts towards the daily limit, answered or not: an unreachable server is not asked
        // again each time the add screen opens.
        record.lastAttempt = Date()
        record.lastLanguage = language
        save(record, key: key)
        // In its own task: the add screen's `.task` is cancelled when the screen closes or its vault state is
        // read, and a cancelled request would count as a failure and clear what is kept.
        let client = client
        let etag = serverNoticesIfNoneMatch(record.cache, language: language)
        let outcome = await Task { await client.fetch(base: base, language: language, etag: etag) }.value
        // Read again after the await: a dismissal may have landed meanwhile.
        var latest = records[key] ?? record
        latest.cache = updatedServerNoticesCache(latest.cache, after: outcome, language: language)
        save(latest, key: key)
    }

    // MARK: - Storage

    private func save(_ record: Record, key: String) {
        records[key] = record
        guard let fileURL, let data = try? JSONEncoder().encode(records) else { return }
        do {
            try FileManager.default.createDirectory(
                at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: fileURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            var url = fileURL
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            try url.setResourceValues(values)
        } catch {
            // Only a cache: what is in memory still shows, and the next read writes it again.
        }
    }

    static var defaultFileURL: URL? {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("server-notices.json")
    }
}

/// `GET {server}/notices`. No credentials: the route is public and the same for everyone, so neither the
/// API key nor a vault token is sent (the call reveals only the phone's IP address to the server).
struct ServerNoticesClient: Sendable {

    private let session: URLSession

    init(session: URLSession? = nil) {
        if let session {
            self.session = session
            return
        }
        // Ephemeral, so no URL cache stands between the app and its own If-None-Match: a 304 must reach the
        // store as a 304. No redirects: the address the person set is the only one asked.
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 15
        config.timeoutIntervalForResource = 30
        config.waitsForConnectivity = false
        self.session = URLSession(configuration: config, delegate: NoRedirectDelegate(), delegateQueue: nil)
    }

    func fetch(base: URL, language: String, etag: String?) async -> ServerNoticesFetchOutcome {
        guard let url = serverNoticesURL(base: base) else { return .nothing }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue(language, forHTTPHeaderField: "Accept-Language")
        if let etag { request.setValue(etag, forHTTPHeaderField: "If-None-Match") }
        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else { return .nothing }
            return serverNoticesFetchOutcome(
                statusCode: http.statusCode, body: data, etag: http.value(forHTTPHeaderField: "ETag"))
        } catch {
            // Offline, a timeout, a refused certificate: nothing to show, like any other failure.
            return serverNoticesFetchOutcome(statusCode: nil, body: nil, etag: nil)
        }
    }
}
