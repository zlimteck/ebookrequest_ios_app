import Foundation

/// Admin ebook storage configuration (`/api/admin/book-storage/*`) — where downloaded ebook
/// files physically live: local disk (default), WebDAV, or S3-compatible storage. Server-side
/// feature marked beta. Migration between modes is a background job, tracked via `migrationStatus()`
/// polling rather than a single long-lived request.
struct BookStorageService {
    let client: APIClient

    private struct TestResponse: Decodable { let success: Bool; let error: String? }
    private struct MigrateStartResponse: Decodable { let success: Bool; let started: Bool }

    func config() async throws -> BookStorageConfig {
        try await client.send(APIEndpoint(path: "/api/admin/book-storage/config"))
    }

    private struct ConfigPayload: Encodable {
        var fileStorageMode: String
        var bookStorageWebdavUrl: String
        var bookStorageWebdavUsername: String
        var bookStorageWebdavPassword: String?
        var _hasBookStorageWebdavPassword: Bool
        var bookStorageS3Endpoint: String
        var bookStorageS3Bucket: String
        var bookStorageS3Region: String
        var bookStorageS3AccessKeyId: String
        var bookStorageS3Prefix: String
        var bookStorageS3SecretAccessKey: String?
        var _hasBookStorageS3SecretAccessKey: Bool
    }

    func updateConfig(
        _ config: BookStorageConfig,
        webdavPassword: String?,
        s3SecretAccessKey: String?
    ) async throws {
        let payload = ConfigPayload(
            fileStorageMode: config.fileStorageMode.rawValue,
            bookStorageWebdavUrl: config.bookStorageWebdavUrl, bookStorageWebdavUsername: config.bookStorageWebdavUsername,
            bookStorageWebdavPassword: webdavPassword, _hasBookStorageWebdavPassword: config.hasBookStorageWebdavPassword,
            bookStorageS3Endpoint: config.bookStorageS3Endpoint, bookStorageS3Bucket: config.bookStorageS3Bucket,
            bookStorageS3Region: config.bookStorageS3Region, bookStorageS3AccessKeyId: config.bookStorageS3AccessKeyId,
            bookStorageS3Prefix: config.bookStorageS3Prefix,
            bookStorageS3SecretAccessKey: s3SecretAccessKey, _hasBookStorageS3SecretAccessKey: config.hasBookStorageS3SecretAccessKey
        )
        let endpoint = try APIEndpoint.json("/api/admin/book-storage/config", method: .put, body: payload, encoder: await client.jsonEncoder)
        try await client.send(endpoint)
    }

    /// Doesn't need the `_has...` flags the save payload does — the server falls back to the
    /// already-saved secret itself (by re-reading its own config doc) when the password field is
    /// empty/masked, no id/lookup needed since there's only ever one book-storage config.
    func testConnection(_ config: BookStorageConfig, webdavPassword: String?, s3SecretAccessKey: String?) async throws {
        struct Payload: Encodable {
            var fileStorageMode: String
            var bookStorageWebdavUrl: String
            var bookStorageWebdavUsername: String
            var bookStorageWebdavPassword: String?
            var bookStorageS3Endpoint: String
            var bookStorageS3Bucket: String
            var bookStorageS3Region: String
            var bookStorageS3AccessKeyId: String
            var bookStorageS3SecretAccessKey: String?
        }
        let payload = Payload(
            fileStorageMode: config.fileStorageMode.rawValue,
            bookStorageWebdavUrl: config.bookStorageWebdavUrl, bookStorageWebdavUsername: config.bookStorageWebdavUsername,
            bookStorageWebdavPassword: webdavPassword,
            bookStorageS3Endpoint: config.bookStorageS3Endpoint, bookStorageS3Bucket: config.bookStorageS3Bucket,
            bookStorageS3Region: config.bookStorageS3Region, bookStorageS3AccessKeyId: config.bookStorageS3AccessKeyId,
            bookStorageS3SecretAccessKey: s3SecretAccessKey
        )
        let endpoint = try APIEndpoint.json("/api/admin/book-storage/test", method: .post, body: payload, encoder: await client.jsonEncoder)
        try await client.send(endpoint)
    }

    /// Starts copying local files to the configured remote destination — fire-and-forget, poll
    /// `migrationStatus()` for progress. 409 (conflict) if one's already running.
    func migrateToRemote() async throws {
        try await client.send(APIEndpoint(path: "/api/admin/book-storage/migrate", method: .post, contentType: nil))
    }

    /// Reverse direction — works even if the active mode has already been switched back to
    /// `local`, since the remote credentials stay saved for exactly this purpose.
    func migrateToLocal() async throws {
        try await client.send(APIEndpoint(path: "/api/admin/book-storage/migrate-back", method: .post, contentType: nil))
    }

    func migrationStatus() async throws -> BookStorageMigrationStatus {
        try await client.send(APIEndpoint(path: "/api/admin/book-storage/migrate/status"))
    }

    func stats() async throws -> BookStorageStats {
        try await client.send(APIEndpoint(path: "/api/admin/book-storage/stats"))
    }
}
