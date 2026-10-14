import Foundation

/// `GET/PUT /api/admin/backup/auto-config` — the periodic backup schedule, separate from the
/// remote destinations it may also copy to (see `BackupDestination`). Restoring a backup is
/// intentionally **not** exposed from this app (see `BackupView`'s doc comment) — only export,
/// scheduling, destinations, and history.
struct BackupAutoConfig: Codable, Equatable, Sendable {
    var enabled: Bool
    var cronInterval: Int
    var backupRetentionCount: Int
    var hasBackupEncryptionPassword: Bool
    var lastRestoreAt: Date?

    enum CodingKeys: String, CodingKey {
        case enabled, cronInterval, backupRetentionCount, lastRestoreAt
        case hasBackupEncryptionPassword = "_hasBackupEncryptionPassword"
    }
}

/// `GET/POST/PUT/DELETE /api/admin/backup/destinations` — a remote copy target for automatic
/// backups (in addition to the local `data/backups` folder), S3-compatible storage or WebDAV.
struct BackupDestination: Codable, Identifiable, Equatable, Sendable {
    enum Kind: String, Codable, CaseIterable, Identifiable, Sendable {
        case s3, webdav
        var id: String { rawValue }
        var displayName: String {
            switch self {
            case .s3: return "S3"
            case .webdav: return "WebDAV"
            }
        }
    }

    var id: String
    var type: Kind
    var label: String
    var webdavUrl: String
    var webdavUsername: String
    var hasWebdavPassword: Bool
    var s3Endpoint: String
    var s3Bucket: String
    var s3Region: String
    var s3AccessKeyId: String
    var s3Prefix: String
    var hasS3SecretAccessKey: Bool

    enum CodingKeys: String, CodingKey {
        case id, type, label, webdavUrl, webdavUsername, s3Endpoint, s3Bucket, s3Region, s3AccessKeyId, s3Prefix
        case hasWebdavPassword = "_hasWebdavPassword"
        case hasS3SecretAccessKey = "_hasS3SecretAccessKey"
    }
}

/// `GET /api/admin/backup/history` — a locally-stored backup file (manual or from the periodic
/// cron), downloadable or deletable individually. `.zip.enc` means it was encrypted with the
/// configured backup password.
struct BackupHistoryEntry: Decodable, Identifiable, Equatable, Sendable {
    let filename: String
    let size: Int
    let createdAt: Date

    var id: String { filename }
    var isEncrypted: Bool { filename.hasSuffix(".enc") }
}
