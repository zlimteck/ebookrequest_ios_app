import Foundation
import Observation

/// Aggregates the small "needs attention" signals already available elsewhere in the app into
/// badge counts for the admin menu — no new server endpoints, just surfacing what
/// `AdminDashboardView`/`ConnectorsView`/`RelayAdminView`/`UpdatesView` already fetch on their
/// own screens, one level up so it's visible before drilling in.
@MainActor
@Observable
final class AdminHomeViewModel {
    var pendingRequestsCount = 0
    var reportedRequestsCount = 0
    var unhealthyConnectorsCount = 0
    var relayPendingCount = 0
    var updateAvailable = false

    private let adminService: AdminService
    private let releasesService: ReleasesService
    private let relayCredentialsStore = RelayAdminCredentialsStore()

    init(client: APIClient) {
        self.adminService = AdminService(client: client)
        self.releasesService = ReleasesService(client: client)
    }

    func load() async {
        async let statsLoad: Void = loadRequestsBadge()
        async let healthLoad: Void = loadConnectorsBadge()
        async let relayLoad: Void = loadRelayBadge()
        async let updateLoad: Void = loadUpdateBadge()
        _ = await (statsLoad, healthLoad, relayLoad, updateLoad)
    }

    private func loadRequestsBadge() async {
        guard let stats = try? await adminService.stats() else { return }
        pendingRequestsCount = stats.requests.pending
        reportedRequestsCount = stats.requests.reported
    }

    private func loadConnectorsBadge() async {
        guard let health = try? await adminService.health() else { return }
        unhealthyConnectorsCount = health.entries.filter { $0.status?.isEnabled == true && $0.status?.isHealthy == false }.count
    }

    /// Only meaningful for whoever has the relay's `ADMIN_SECRET` saved on this device — a
    /// requester without it simply never sees this badge (see `RelayAdminViewModel`).
    private func loadRelayBadge() async {
        guard let credentials = relayCredentialsStore.load() else { return }
        let service = APNsRelayAdminService(relayURL: credentials.url, adminSecret: credentials.secret)
        guard let pending = try? await service.pendingRequests() else { return }
        relayPendingCount = pending.count
    }

    private func loadUpdateBadge() async {
        guard let result = try? await releasesService.updateCheck() else { return }
        updateAvailable = result.updateAvailable
    }
}
