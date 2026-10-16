import Foundation
import Observation

@MainActor
@Observable
final class BackupViewModel {
    // Manual export
    var isExporting = false
    var exportErrorMessage: String?
    /// Set once a zip has been fetched, so the view can present a share sheet / file exporter.
    var exportedFileURL: URL?

    // Schedule
    var autoEnabled = false
    var cronIntervalText = "24"
    var retentionCountText = "7"
    var encryptionPassword = ""
    var hasEncryptionPassword = false
    var lastRestoreAt: Date?
    var isLoadingConfig = false
    var isSavingConfig = false
    var isRunningNow = false
    var configErrorMessage: String?

    // Destinations
    var destinations: [BackupDestination] = []
    var isLoadingDestinations = false
    var destinationsErrorMessage: String?

    // History
    var history: [BackupHistoryEntry] = []
    var isLoadingHistory = false
    var historyErrorMessage: String?
    var downloadedFileURL: URL?

    // Live connection status per destination, shown inline instead of making the admin go check
    // the dashboard separately — keyed by `BackupDestination.id`. Refreshed automatically on
    // every `load()` (initial appearance and pull-to-refresh), no separate manual trigger.
    // Seeded from the last known results (`UserDefaults`) so reopening this screen shows them
    // immediately instead of a blank flash while the fresh check is still in flight — optimistic,
    // not a source of truth: `load()` always re-checks right away.
    var destinationHealth: [String: RemoteBackupDestinationHealth] = [:]

    private let service: BackupService
    private let adminService: AdminService
    private static let lastKnownConnectedDefaultsKey = "backup.lastKnownConnectedByDestination"

    init(client: APIClient) {
        self.service = BackupService(client: client)
        self.adminService = AdminService(client: client)
        if let saved = UserDefaults.standard.dictionary(forKey: Self.lastKnownConnectedDefaultsKey) as? [String: Bool] {
            destinationHealth = saved.mapValues { connected in
                RemoteBackupDestinationHealth(id: "", type: "", label: "", connected: connected, target: nil, error: nil)
            }
        }
    }

    private static func persist(_ health: [String: RemoteBackupDestinationHealth]) {
        UserDefaults.standard.set(health.mapValues { $0.connected }, forKey: lastKnownConnectedDefaultsKey)
    }

    func load() async {
        async let config = service.autoConfig()
        async let dests = service.destinations()
        async let hist = service.history()
        async let health = adminService.health()

        isLoadingConfig = true
        isLoadingDestinations = true
        isLoadingHistory = true

        if let c = try? await config {
            autoEnabled = c.enabled
            cronIntervalText = String(c.cronInterval)
            retentionCountText = String(c.backupRetentionCount)
            hasEncryptionPassword = c.hasBackupEncryptionPassword
            // The server doesn't echo the real password back, just the has-flag — but every
            // other masked-secret field in this app (Valentine, Prowlarr, Ultim-Zone...) has the
            // server send the literal "••••••••" placeholder string as the field's own value, so
            // the SecureField visibly shows it's set instead of looking indistinguishable from
            // empty. Synthesize the same sentinel here for a consistent look; `saveConfig()`
            // below already treats it as "leave unchanged", matching the PUT route's own check.
            encryptionPassword = c.hasBackupEncryptionPassword ? "••••••••" : ""
            lastRestoreAt = c.lastRestoreAt
        }
        isLoadingConfig = false

        destinations = (try? await dests) ?? []
        isLoadingDestinations = false

        history = (try? await hist) ?? []
        isLoadingHistory = false

        if let healthResult = try? await health {
            destinationHealth = Dictionary(uniqueKeysWithValues: (healthResult.remoteBackupDestinations ?? []).map { ($0.id, $0) })
            Self.persist(destinationHealth)
        }
    }

    // MARK: Manual export

    func exportBackup(password: String?) async {
        isExporting = true
        exportErrorMessage = nil
        defer { isExporting = false }
        do {
            let data = try await service.export(password: password?.isEmpty == false ? password : nil)
            let suffix = (password?.isEmpty == false) ? ".zip.enc" : ".zip"
            let filename = "ebookrequest-backup-\(Self.dateStamp())\(suffix)"
            let url = FileManager.default.temporaryDirectory.appendingPathComponent(filename)
            try data.write(to: url)
            exportedFileURL = url
        } catch let error as APIError {
            exportErrorMessage = error.errorDescription
        } catch {
            exportErrorMessage = error.localizedDescription
        }
    }

    private static func dateStamp() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: Date())
    }

    // MARK: Schedule

    func saveConfig() async {
        isSavingConfig = true
        configErrorMessage = nil
        defer { isSavingConfig = false }
        do {
            try await service.updateAutoConfig(
                enabled: autoEnabled,
                cronInterval: Int(cronIntervalText) ?? 24,
                backupRetentionCount: Int(retentionCountText) ?? 7,
                encryptionPassword: encryptionPassword.isEmpty ? nil : encryptionPassword,
                hasEncryptionPassword: hasEncryptionPassword
            )
            if !encryptionPassword.isEmpty { hasEncryptionPassword = true }
        } catch let error as APIError {
            configErrorMessage = error.errorDescription
        } catch {
            configErrorMessage = error.localizedDescription
        }
    }

    func runAutoBackupNow() async {
        isRunningNow = true
        configErrorMessage = nil
        defer { isRunningNow = false }
        do {
            try await service.runAutoBackupNow()
            history = (try? await service.history()) ?? history
        } catch let error as APIError {
            configErrorMessage = error.errorDescription
        } catch {
            configErrorMessage = error.localizedDescription
        }
    }

    // MARK: Destinations

    func saveDestination(_ destination: BackupDestination, webdavPassword: String?, s3SecretAccessKey: String?, isNew: Bool) async -> Bool {
        destinationsErrorMessage = nil
        do {
            let saved: BackupDestination
            if isNew {
                saved = try await service.createDestination(destination, webdavPassword: webdavPassword, s3SecretAccessKey: s3SecretAccessKey)
                destinations.append(saved)
            } else {
                saved = try await service.updateDestination(destination, webdavPassword: webdavPassword, s3SecretAccessKey: s3SecretAccessKey)
                if let index = destinations.firstIndex(where: { $0.id == saved.id }) {
                    destinations[index] = saved
                }
            }
            return true
        } catch let error as APIError {
            destinationsErrorMessage = error.errorDescription
            return false
        } catch {
            destinationsErrorMessage = error.localizedDescription
            return false
        }
    }

    func testDestination(_ destination: BackupDestination, webdavPassword: String?, s3SecretAccessKey: String?) async -> Bool {
        destinationsErrorMessage = nil
        do {
            try await service.testDestination(destination, webdavPassword: webdavPassword, s3SecretAccessKey: s3SecretAccessKey)
            return true
        } catch let error as APIError {
            destinationsErrorMessage = error.errorDescription
            return false
        } catch {
            destinationsErrorMessage = error.localizedDescription
            return false
        }
    }

    func deleteDestination(_ destination: BackupDestination) async {
        do {
            try await service.deleteDestination(id: destination.id)
            destinations.removeAll { $0.id == destination.id }
        } catch let error as APIError {
            destinationsErrorMessage = error.errorDescription
        } catch {
            destinationsErrorMessage = error.localizedDescription
        }
    }

    // MARK: History

    func downloadHistoryFile(_ entry: BackupHistoryEntry) async {
        historyErrorMessage = nil
        do {
            let data = try await service.downloadHistoryFile(entry.filename)
            let url = FileManager.default.temporaryDirectory.appendingPathComponent(entry.filename)
            try data.write(to: url)
            downloadedFileURL = url
        } catch let error as APIError {
            historyErrorMessage = error.errorDescription
        } catch {
            historyErrorMessage = error.localizedDescription
        }
    }

    func deleteHistoryFile(_ entry: BackupHistoryEntry) async {
        do {
            try await service.deleteHistoryFile(entry.filename)
            history.removeAll { $0.id == entry.id }
        } catch let error as APIError {
            historyErrorMessage = error.errorDescription
        } catch {
            historyErrorMessage = error.localizedDescription
        }
    }
}
