import Foundation

/// `GET/PUT /api/users/hardcover` — `apiKey` always comes back masked (`••••••••`) once set,
/// never the real value; `hasApiKey` is what the UI should actually check.
struct HardcoverConfig: Decodable, Sendable {
    let enabled: Bool
    let apiKey: String
    let hasApiKey: Bool
    let keyUpdatedAt: Date?
    /// Most recent `ReadingList.hardcoverSync.syncedAt` across the user's library — added
    /// server-side alongside Calibre-Web's equivalent field; `nil` until deployed to prod or
    /// until nothing has synced yet.
    let lastSync: Date?

    enum CodingKeys: String, CodingKey {
        case enabled, apiKey, lastSync
        case hasApiKey = "_hasApiKey"
        case keyUpdatedAt = "_keyUpdatedAt"
    }
}

struct HardcoverTestResult: Decodable, Sendable {
    let success: Bool
    let message: String?
}

struct HardcoverSyncNowResult: Decodable, Sendable {
    let success: Bool
    let message: String?
}

struct HardcoverImportResult: Decodable, Sendable {
    let success: Bool
    let message: String?
    let imported: Int?
    let skipped: Int?
}
