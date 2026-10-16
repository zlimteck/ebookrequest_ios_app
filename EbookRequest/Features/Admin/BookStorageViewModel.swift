import Foundation
import Observation
import UserNotifications

@MainActor
@Observable
final class BookStorageViewModel {
    var mode: BookStorageConfig.Mode = .local
    var webdavUrl = ""
    var webdavUsername = ""
    var webdavPassword = ""
    var hasWebdavPassword = false
    var s3Endpoint = ""
    var s3Bucket = ""
    var s3Region = "auto"
    var s3AccessKeyId = ""
    var s3Prefix = ""
    var s3SecretAccessKey = ""
    var hasS3SecretAccessKey = false

    var isLoading = false
    var isSaving = false
    var isTesting = false
    var testResult: Bool?
    var errorMessage: String?

    var stats: BookStorageStats?

    // Live connection status for the active remote mode, shown inline instead of making the
    // admin go check the dashboard separately. Refreshed automatically on every `load()`
    // (initial appearance and pull-to-refresh), no separate manual trigger. Seeded from the last
    // known result (`UserDefaults`, see below) so leaving and reopening this screen shows the
    // last-known state immediately instead of a blank/neutral flash while the fresh check is
    // still in flight — optimistic, not a source of truth: `load()` always re-checks right away,
    // this only smooths the instant between the view appearing and that check resolving.
    var connectionHealth: BookStorageHealthStatus?

    // Migration
    var migrationStatus: BookStorageMigrationStatus?
    var migrationErrorMessage: String?
    private var pollTask: Task<Void, Never>?

    private let service: BookStorageService
    private let adminService: AdminService
    private static let lastKnownModeDefaultsKey = "bookStorage.lastKnownMode"
    private static let lastKnownConnectedDefaultsKey = "bookStorage.lastKnownConnected"

    init(client: APIClient) {
        self.service = BookStorageService(client: client)
        self.adminService = AdminService(client: client)
        if let lastMode = UserDefaults.standard.string(forKey: Self.lastKnownModeDefaultsKey) {
            let wasConnected = UserDefaults.standard.bool(forKey: Self.lastKnownConnectedDefaultsKey)
            connectionHealth = BookStorageHealthStatus(mode: lastMode, connected: wasConnected, url: nil, error: nil)
        }
    }

    /// Called whenever a real (non-seeded) result comes back from the server, so the next time
    /// this screen opens it can show this result immediately instead of a blank state.
    private static func persist(_ health: BookStorageHealthStatus) {
        UserDefaults.standard.set(health.mode, forKey: lastKnownModeDefaultsKey)
        UserDefaults.standard.set(health.connected == true, forKey: lastKnownConnectedDefaultsKey)
    }

    func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        async let configResult = service.config()
        async let statsResult = service.stats()
        async let statusResult = service.migrationStatus()
        async let healthResult = adminService.health()

        do {
            let config = try await configResult
            mode = config.fileStorageMode
            webdavUrl = config.bookStorageWebdavUrl
            webdavUsername = config.bookStorageWebdavUsername
            hasWebdavPassword = config.hasBookStorageWebdavPassword
            webdavPassword = config.hasBookStorageWebdavPassword ? "••••••••" : ""
            s3Endpoint = config.bookStorageS3Endpoint
            s3Bucket = config.bookStorageS3Bucket
            s3Region = config.bookStorageS3Region
            s3AccessKeyId = config.bookStorageS3AccessKeyId
            s3Prefix = config.bookStorageS3Prefix
            hasS3SecretAccessKey = config.hasBookStorageS3SecretAccessKey
            s3SecretAccessKey = config.hasBookStorageS3SecretAccessKey ? "••••••••" : ""
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }

        stats = try? await statsResult
        let status = try? await statusResult
        migrationStatus = status
        if status?.running == true {
            startPolling()
        }
        if let fresh = (try? await healthResult)?.bookStorage {
            connectionHealth = fresh
            if fresh.mode != "local" { Self.persist(fresh) }
        }
    }

    private func currentConfig() -> BookStorageConfig {
        BookStorageConfig(
            fileStorageMode: mode,
            bookStorageWebdavUrl: webdavUrl, bookStorageWebdavUsername: webdavUsername, hasBookStorageWebdavPassword: hasWebdavPassword,
            bookStorageS3Endpoint: s3Endpoint, bookStorageS3Bucket: s3Bucket, bookStorageS3Region: s3Region,
            bookStorageS3AccessKeyId: s3AccessKeyId, bookStorageS3Prefix: s3Prefix, hasBookStorageS3SecretAccessKey: hasS3SecretAccessKey
        )
    }

    private var webdavPasswordPayload: String? { webdavPassword.isEmpty ? nil : webdavPassword }
    private var s3SecretPayload: String? { s3SecretAccessKey.isEmpty ? nil : s3SecretAccessKey }

    func save() async {
        isSaving = true
        errorMessage = nil
        defer { isSaving = false }
        do {
            try await service.updateConfig(currentConfig(), webdavPassword: webdavPasswordPayload, s3SecretAccessKey: s3SecretPayload)
            if !webdavPassword.isEmpty { hasWebdavPassword = true }
            if !s3SecretAccessKey.isEmpty { hasS3SecretAccessKey = true }
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func testConnection() async {
        isTesting = true
        testResult = nil
        errorMessage = nil
        defer { isTesting = false }
        do {
            try await service.testConnection(currentConfig(), webdavPassword: webdavPasswordPayload, s3SecretAccessKey: s3SecretPayload)
            testResult = true
        } catch let error as APIError {
            testResult = false
            errorMessage = error.errorDescription
        } catch {
            testResult = false
            errorMessage = error.localizedDescription
        }
    }

    // MARK: Migration

    func startMigrationToRemote() async {
        migrationErrorMessage = nil
        do {
            try await service.migrateToRemote()
            startPolling()
        } catch let error as APIError {
            migrationErrorMessage = error.errorDescription
        } catch {
            migrationErrorMessage = error.localizedDescription
        }
    }

    func startMigrationToLocal() async {
        migrationErrorMessage = nil
        do {
            try await service.migrateToLocal()
            startPolling()
        } catch let error as APIError {
            migrationErrorMessage = error.errorDescription
        } catch {
            migrationErrorMessage = error.localizedDescription
        }
    }

    /// Polls every 2s while a migration is running, stops itself once `running` flips back to
    /// false — cancelled automatically if the view disappears (`stopPolling()`, see `BookStorageView`).
    private func startPolling() {
        pollTask?.cancel()
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                let status = try? await self.service.migrationStatus()
                self.migrationStatus = status
                if status?.running != true {
                    if let status, status.running == false {
                        self.stats = try? await self.service.stats()
                        // `startPolling()` is only ever called right after triggering a migration
                        // or from `load()` when one was already `running` — so reaching here always
                        // means a migration this session observed as running has just finished,
                        // worth a notification since a large transfer can easily outlast the admin
                        // staying on this screen (or even the app staying foregrounded).
                        await Self.notifyMigrationFinished(status)
                    }
                    return
                }
                try? await Task.sleep(for: .seconds(2))
            }
        }
    }

    private static func notifyMigrationFinished(_ status: BookStorageMigrationStatus) async {
        let content = UNMutableNotificationContent()
        content.title = "Migration du stockage terminée"
        let directionText = status.direction == .toLocal ? "distant → local" : "local → distant"
        if let error = status.error {
            content.body = "Migration \(directionText) : échec (\(error))."
        } else {
            content.body = "Migration \(directionText) : \(status.copied) copié(s), \(status.failed) échec(s)."
        }
        content.sound = .default
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        try? await UNUserNotificationCenter.current().add(request)
    }

    func stopPolling() {
        pollTask?.cancel()
        pollTask = nil
    }
}
