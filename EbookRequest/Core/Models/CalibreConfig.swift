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

struct CalibreSyncResult: Decodable {
    let pushed: Int
    let failed: Int
    let skipped: Int
    let total: Int?
    let lastSync: Date?
    let message: String?
}
