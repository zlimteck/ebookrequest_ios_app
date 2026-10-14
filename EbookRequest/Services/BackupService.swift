import Foundation

/// Admin backup/export management (`/api/admin/backup/*`). Deliberately does NOT expose
/// `POST /backup/restore` — restoring replaces all server data and is irreversible, best done
/// from the web admin where there's room for the full double-confirmation flow and no risk of an
/// accidental tap. See `BackupView`'s doc comment.
struct BackupService {
    let client: APIClient

    private struct DestinationsResponse: Decodable { let destinations: [BackupDestination] }
    private struct DestinationResponse: Decodable { let success: Bool; let destination: BackupDestination }
    private struct HistoryResponse: Decodable { let backups: [BackupHistoryEntry] }
    private struct AutoRunResponse: Decodable { let success: Bool; let filename: String }

    // MARK: Manual export

    /// Downloads the zip directly (no JSON envelope) — optionally encrypted if `password` is set.
    func export(password: String?) async throws -> Data {
        struct Payload: Encodable { let password: String? }
        let endpoint = try APIEndpoint.json("/api/admin/backup/export", method: .post, body: Payload(password: password), encoder: await client.jsonEncoder)
        return try await client.sendForData(endpoint)
    }

    // MARK: Schedule

    func autoConfig() async throws -> BackupAutoConfig {
        try await client.send(APIEndpoint(path: "/api/admin/backup/auto-config"))
    }

    func updateAutoConfig(enabled: Bool, cronInterval: Int, backupRetentionCount: Int, encryptionPassword: String?, hasEncryptionPassword: Bool) async throws {
        struct Payload: Encodable {
            let enabled: Bool
            let cronInterval: Int
            let backupRetentionCount: Int
            let backupEncryptionPassword: String?
            let _hasBackupEncryptionPassword: Bool
        }
        let payload = Payload(
            enabled: enabled, cronInterval: cronInterval, backupRetentionCount: backupRetentionCount,
            backupEncryptionPassword: encryptionPassword, _hasBackupEncryptionPassword: hasEncryptionPassword
        )
        let endpoint = try APIEndpoint.json("/api/admin/backup/auto-config", method: .put, body: payload, encoder: await client.jsonEncoder)
        try await client.send(endpoint)
    }

    @discardableResult
    func runAutoBackupNow() async throws -> String {
        let response: AutoRunResponse = try await client.send(
            APIEndpoint(path: "/api/admin/backup/auto-run-now", method: .post, contentType: nil)
        )
        return response.filename
    }

    // MARK: Remote destinations

    func destinations() async throws -> [BackupDestination] {
        let response: DestinationsResponse = try await client.send(APIEndpoint(path: "/api/admin/backup/destinations"))
        return response.destinations
    }

    private struct DestinationPayload: Encodable {
        /// Only needed for `testDestination` — that route has no `:id` in its URL (unlike
        /// update/delete), so it's the only way the server can look up an already-saved secret
        /// when the password field was left masked/empty. `nil` for create/update, which pass
        /// their id via the URL path instead.
        var id: String?
        var type: String
        var label: String
        var webdavUrl: String
        var webdavUsername: String
        var webdavPassword: String?
        var s3Endpoint: String
        var s3Bucket: String
        var s3Region: String
        var s3AccessKeyId: String
        var s3Prefix: String
        var s3SecretAccessKey: String?
    }

    @discardableResult
    func createDestination(_ destination: BackupDestination, webdavPassword: String?, s3SecretAccessKey: String?) async throws -> BackupDestination {
        let payload = DestinationPayload(
            id: nil, type: destination.type.rawValue, label: destination.label,
            webdavUrl: destination.webdavUrl, webdavUsername: destination.webdavUsername, webdavPassword: webdavPassword,
            s3Endpoint: destination.s3Endpoint, s3Bucket: destination.s3Bucket, s3Region: destination.s3Region,
            s3AccessKeyId: destination.s3AccessKeyId, s3Prefix: destination.s3Prefix, s3SecretAccessKey: s3SecretAccessKey
        )
        let endpoint = try APIEndpoint.json("/api/admin/backup/destinations", method: .post, body: payload, encoder: await client.jsonEncoder)
        let response: DestinationResponse = try await client.send(endpoint)
        return response.destination
    }

    @discardableResult
    func updateDestination(_ destination: BackupDestination, webdavPassword: String?, s3SecretAccessKey: String?) async throws -> BackupDestination {
        let payload = DestinationPayload(
            id: destination.id, type: destination.type.rawValue, label: destination.label,
            webdavUrl: destination.webdavUrl, webdavUsername: destination.webdavUsername, webdavPassword: webdavPassword,
            s3Endpoint: destination.s3Endpoint, s3Bucket: destination.s3Bucket, s3Region: destination.s3Region,
            s3AccessKeyId: destination.s3AccessKeyId, s3Prefix: destination.s3Prefix, s3SecretAccessKey: s3SecretAccessKey
        )
        let endpoint = try APIEndpoint.json("/api/admin/backup/destinations/\(destination.id)", method: .put, body: payload, encoder: await client.jsonEncoder)
        let response: DestinationResponse = try await client.send(endpoint)
        return response.destination
    }

    func deleteDestination(id: String) async throws {
        try await client.send(APIEndpoint(path: "/api/admin/backup/destinations/\(id)", method: .delete, contentType: nil))
    }

    func testDestination(_ destination: BackupDestination, webdavPassword: String?, s3SecretAccessKey: String?) async throws {
        let payload = DestinationPayload(
            id: destination.id.isEmpty ? nil : destination.id, type: destination.type.rawValue, label: destination.label,
            webdavUrl: destination.webdavUrl, webdavUsername: destination.webdavUsername, webdavPassword: webdavPassword,
            s3Endpoint: destination.s3Endpoint, s3Bucket: destination.s3Bucket, s3Region: destination.s3Region,
            s3AccessKeyId: destination.s3AccessKeyId, s3Prefix: destination.s3Prefix, s3SecretAccessKey: s3SecretAccessKey
        )
        let endpoint = try APIEndpoint.json("/api/admin/backup/destinations/test", method: .post, body: payload, encoder: await client.jsonEncoder)
        try await client.send(endpoint)
    }

    // MARK: History

    func history() async throws -> [BackupHistoryEntry] {
        let response: HistoryResponse = try await client.send(APIEndpoint(path: "/api/admin/backup/history"))
        return response.backups
    }

    func downloadHistoryFile(_ filename: String) async throws -> Data {
        try await client.sendForData(APIEndpoint(path: "/api/admin/backup/history/\(filename)"))
    }

    func deleteHistoryFile(_ filename: String) async throws {
        try await client.send(APIEndpoint(path: "/api/admin/backup/history/\(filename)", method: .delete, contentType: nil))
    }
}
