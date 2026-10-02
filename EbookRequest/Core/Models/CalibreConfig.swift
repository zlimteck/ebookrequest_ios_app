import Foundation

struct CalibreShelf: Decodable, Encodable, Equatable, Identifiable {
    var name: String
    var isDefault: Bool

    var id: String { name }
}

/// A shelf discovered live on the user's Calibre-Web server (`GET /calibre/shelves`) —
/// distinct from `CalibreShelf` since the server only returns an id/name pair here,
/// with no `isDefault` (that's only meaningful for shelves already saved in our config).
struct CalibreDiscoveredShelf: Decodable, Identifiable {
    let id: String
    let name: String

    private enum CodingKeys: String, CodingKey { case id, name }

    /// Calibre-Web shelf ids are integers (both the "nextgen" JSON API and the scraped classic
    /// pages end up as JSON numbers on our server), which a plain `String` decode rejects — the
    /// whole response then failed with "Impossible de lire la réponse du serveur" as soon as one
    /// shelf existed, while the web client (JavaScript, no types) read the same payload fine.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeFlexibleString(forKey: .id)
        name = try container.decode(String.self, forKey: .name)
    }
}

extension KeyedDecodingContainer {
    /// Accepts a JSON string or integer for a field the app only ever treats as an opaque id.
    func decodeFlexibleString(forKey key: Key) throws -> String {
        if let string = try? decode(String.self, forKey: key) { return string }
        if let integer = try? decode(Int.self, forKey: key) { return String(integer) }
        throw DecodingError.typeMismatch(
            String.self,
            DecodingError.Context(codingPath: codingPath + [key], debugDescription: "Expected a string or an integer")
        )
    }

    /// Optional variant: absent or `null` is `nil`, anything else must be a string or integer.
    func decodeFlexibleStringIfPresent(forKey key: Key) throws -> String? {
        guard contains(key), try !decodeNil(forKey: key) else { return nil }
        return try decodeFlexibleString(forKey: key)
    }
}

struct CalibreConfig: Decodable {
    let enabled: Bool
    let url: String
    let username: String
    let hasPassword: Bool
    let shelves: [CalibreShelf]
    let apiFlavor: String
    let apiFlavorSource: String
    let lastSync: Date?

    private enum CodingKeys: String, CodingKey {
        case enabled, url, username, hasPassword, shelves, apiFlavor, apiFlavorSource, lastSync
    }

    /// Decodes each field independently so one unexpected value (e.g. a `lastSync` in a
    /// format the date decoder doesn't recognize) degrades gracefully instead of failing
    /// the whole response — this endpoint mixes server-computed and legacy-document fields,
    /// so it's worth being defensive here even though the shape is otherwise fixed.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        enabled = Self.lenient(container, .enabled) ?? false
        url = Self.lenient(container, .url) ?? ""
        username = Self.lenient(container, .username) ?? ""
        hasPassword = Self.lenient(container, .hasPassword) ?? false
        shelves = Self.lenient(container, .shelves) ?? []
        apiFlavor = Self.lenient(container, .apiFlavor) ?? ""
        apiFlavorSource = Self.lenient(container, .apiFlavorSource) ?? "auto"
        lastSync = Self.lenient(container, .lastSync)
    }

    private static func lenient<T: Decodable>(_ container: KeyedDecodingContainer<CodingKeys>, _ key: CodingKeys) -> T? {
        (try? container.decodeIfPresent(T.self, forKey: key)).flatMap { $0 }
    }
}

struct CalibreTestResult: Decodable {
    let connected: Bool
    let uploadAllowed: Bool?
    let detectedFlavor: String?
    let warning: String?
    let error: String?
}

struct CalibreShelvesResponse: Decodable {
    let shelves: [CalibreDiscoveredShelf]
    let detectedFlavor: String?
}

/// `GET /api/users/calibre/requests/:id/shelves` — live shelf membership for an already-
/// completed request. `shelves` is `nil` when the server couldn't verify (book not yet
/// confirmed in Calibre) rather than an empty array, so callers can tell "confirmed empty" from
/// "unknown" and keep whatever cached selection they already had instead of wrongly clearing it.
struct CalibreRequestShelvesResponse: Decodable {
    let shelves: [String]?
}

/// `POST /api/users/calibre/requests/:id/shelves` — corrects/pushes the shelf selection for an
/// already-completed request (as opposed to `CalibreShelf`'s config-time selection).
struct CalibreShelfPushResult: Decodable {
    struct Failure: Decodable {
        let name: String
        /// `"add"` or `"remove"`.
        let action: String
    }
    let succeeded: [String]?
    let removed: [String]?
    let failed: [Failure]?
    let calibreBookId: String?

    private enum CodingKeys: String, CodingKey { case succeeded, removed, failed, calibreBookId }

    /// `calibreBookId` is a JSON number server-side (parsed with `parseInt`), not a string — a
    /// plain `String?` decode threw on every successful push and surfaced as an unreadable
    /// response even though the shelves had been updated.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        succeeded = try container.decodeIfPresent([String].self, forKey: .succeeded)
        removed = try container.decodeIfPresent([String].self, forKey: .removed)
        failed = try container.decodeIfPresent([Failure].self, forKey: .failed)
        calibreBookId = try container.decodeFlexibleStringIfPresent(forKey: .calibreBookId)
    }
}

/// `POST /api/requests/:id/extra-shelves` — admin-only, pushing a completed request to other
/// (or the owner's own) Calibre-Web accounts.
struct ExtraShelfPushResult: Decodable, Identifiable {
    let userId: String
    let username: String
    /// `"success"`, `"partial"`, or `"failed"`.
    let status: String
    let error: String?

    var id: String { userId }
}

/// `POST /api/users/calibre/sync` now answers immediately — the actual push/fail/skip counts
/// are computed in a background job server-side and arrive later via a `calibre:sync-done`
/// Socket.IO event (and, since the app has no socket connection, a push notification too — see
/// `SessionManager`) rather than in this response. `started` distinguishes "began processing
/// `total` book(s)" from "nothing to sync" (`message` explains the latter, e.g. "Aucun livre à
/// synchroniser").
struct CalibreSyncResult: Decodable {
    let started: Bool
    let total: Int
    let message: String?
}
