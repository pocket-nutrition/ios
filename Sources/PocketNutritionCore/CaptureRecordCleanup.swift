// SPDX-License-Identifier: MPL-2.0

import Foundation

// Capture records in the vault. Each photo or voice capture's result is delivered as a
// `capture` record; once its foods are in the journal it has no use left, and no history of captures is
// kept. The phone deletes those records with an ordinary tombstone, on the journal's sync. Same rule and
// same tests on Android (`CaptureRecordCleanup.kt`).

/// One live `capture` record, as the vault's sync feed last listed it.
public struct CaptureRecordSeen: Codable, Equatable, Sendable {
    public var revision: Int
    /// Re-saved under the user key: a phone has collected its result, which now lives on that phone.
    public var isCollected: Bool
    /// The server's last write to the record (Unix seconds); nil when the server does not say.
    public var updatedAt: Double?

    public init(revision: Int, isCollected: Bool, updatedAt: Double?) {
        self.revision = revision
        self.isCollected = isCollected
        self.updatedAt = updatedAt
    }
}

/// The capture records whose result this phone still waits to import: an entry on its way (`processing`)
/// or with its result in hand (`ready`). Never deleted, whatever their age.
public func captureRecordIdsAwaitingImport(_ entries: [RecognitionEntry]) -> Set<String> {
    Set(entries.filter { $0.state == .processing || $0.state == .ready }.compactMap(\.vaultRecordId))
}

/// The capture records to delete now, sorted.
///
/// A record awaiting import here is always kept. Any other goes when its capture was imported, deleted or
/// dismissed on this phone (`discarded`), when a phone has collected it, or when it is older than the local
/// capture window (`StoredEntries.readyRetentionSeconds`, after which no phone keeps a result to import).
/// A record still sealed, unknown here and younger than that is kept: another phone may be about to
/// collect it.
public func captureRecordsToDelete(
    seen: [String: CaptureRecordSeen], awaitingImport: Set<String>, discarded: Set<String>, now: Double,
    window: Double = StoredEntries.readyRetentionSeconds
) -> [String] {
    seen.filter { id, record in
        guard !awaitingImport.contains(id) else { return false }
        if discarded.contains(id) || record.isCollected { return true }
        guard let updatedAt = record.updatedAt else { return false }
        return now - updatedAt > window
    }.keys.sorted()
}

/// What the phone remembers between two cleanups for one vault account: its own place in the sync feed
/// (from the start, so records written before this version are found too), the live capture records, and
/// the captures discarded here whose record is still to be deleted. Survives offline: a discard waits here
/// until a sync delivers it.
public struct CaptureCleanupState: Codable, Equatable, Sendable {
    public var accountId: String
    public var cursor: Int
    public var seen: [String: CaptureRecordSeen]
    /// Record id to the time its capture was discarded here (Unix seconds).
    public var discarded: [String: Double]

    public init(
        accountId: String, cursor: Int = 0, seen: [String: CaptureRecordSeen] = [:], discarded: [String: Double] = [:]
    ) {
        self.accountId = accountId
        self.cursor = cursor
        self.seen = seen
        self.discarded = discarded
    }

    /// The capture behind this record was imported, deleted or dismissed here.
    public mutating func discard(_ recordId: String, at now: Double) {
        if discarded[recordId] == nil { discarded[recordId] = now }
    }

    /// One `capture` record from the sync feed. A tombstone ends everything known about it.
    public mutating func absorb(id: String, deleted: Bool, record: CaptureRecordSeen) {
        if deleted {
            seen[id] = nil
            discarded[id] = nil
        } else {
            seen[id] = record
        }
    }

    /// A discard whose record never showed up is forgotten after the window: a late delivery is then old
    /// enough to go by age alone.
    public mutating func pruneDiscarded(now: Double, window: Double = StoredEntries.readyRetentionSeconds) {
        discarded = discarded.filter { id, at in seen[id] != nil || now - at <= window }
    }
}

/// Unix seconds from the vault's ISO 8601 timestamps (`2026-12-05T22:41:46.123456Z`, or with `+00:00`),
/// nil if it is not one. Fractions are ignored: the window is days long.
public func vaultTimestampSeconds(_ text: String) -> Double? {
    let chars = Array(text)
    guard chars.count >= 20, chars[10] == "T" || chars[10] == "t" else { return nil }
    var index = 19
    if chars[index] == "." {
        index += 1
        while index < chars.count, chars[index].isASCII, chars[index].isNumber { index += 1 }
    }
    let zone = String(chars[index...])
    let offset: Int
    switch zone {
    case "Z", "z":
        offset = 0
    default:
        let parts = zone.dropFirst().split(separator: ":")
        guard let sign = zone.first, sign == "+" || sign == "-", parts.count == 2,
              let hours = Int(parts[0]), let minutes = Int(parts[1]), parts[0].count == 2, parts[1].count == 2
        else { return nil }
        offset = (sign == "+" ? 1 : -1) * (hours * 3600 + minutes * 60)
    }
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.timeZone = TimeZone(secondsFromGMT: 0)
    formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
    guard let date = formatter.date(from: String(chars[0..<10]) + "T" + String(chars[11..<19])) else { return nil }
    return date.timeIntervalSince1970 - Double(offset)
}
