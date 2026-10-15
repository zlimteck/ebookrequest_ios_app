import Foundation

/// `GET/PUT /api/admin/book-storage/config` — where the server stores downloaded ebook files:
/// the local disk (default, nothing changes for the app), a WebDAV server, or S3-compatible
/// storage. Server-side feature marked beta (issue #45) — only one mode active at a time.
struct BookStorageConfig: Codable, Equatable, Sendable {
    enum Mode: String, Codable, CaseIterable, Identifiable, Sendable {
        case local, webdav, s3
        var id: String { rawValue }
        var displayName: String {
            switch self {
            case .local: return "Local"
            case .webdav: return "WebDAV"
            case .s3: return "S3"
            }
        }
    }

    var fileStorageMode: Mode
    var bookStorageWebdavUrl: String
    var bookStorageWebdavUsername: String
    var hasBookStorageWebdavPassword: Bool
    var bookStorageS3Endpoint: String
    var bookStorageS3Bucket: String
    var bookStorageS3Region: String
    var bookStorageS3AccessKeyId: String
    var bookStorageS3Prefix: String
    var hasBookStorageS3SecretAccessKey: Bool

    enum CodingKeys: String, CodingKey {
        case fileStorageMode, bookStorageWebdavUrl, bookStorageWebdavUsername
        case hasBookStorageWebdavPassword = "_hasBookStorageWebdavPassword"
        case bookStorageS3Endpoint, bookStorageS3Bucket, bookStorageS3Region, bookStorageS3AccessKeyId, bookStorageS3Prefix
        case hasBookStorageS3SecretAccessKey = "_hasBookStorageS3SecretAccessKey"
    }
}

/// `GET /api/admin/book-storage/migrate/status` — progress of a local<->remote migration,
/// polled while `running` is true. `direction` is only meaningful while running or just after a
/// migration completed; absent/nil before the first one ever started this server session.
struct BookStorageMigrationStatus: Decodable, Equatable, Sendable {
    enum Direction: String, Decodable, Sendable {
        case toRemote, toLocal
    }

    let running: Bool
    let direction: Direction?
    let copied: Int
    let failed: Int
    let skipped: Int?
    let total: Int
    let error: String?
}

/// `GET /api/admin/book-storage/stats` — current footprint of the ebook storage, regardless of
/// which mode is active.
struct BookStorageStats: Decodable, Equatable, Sendable {
    let fileCount: Int
    let totalBytes: Int
}
