import Foundation
import Observation

@MainActor
@Observable
final class RequestListViewModel {
    var requests: [BookRequest] = []
    var quota: RequestQuota?
    /// Valentine's own remaining-downloads quota, plus this user's personal slice of it when
    /// relevant — `nil` only when there's no Valentine account configured at all (neither
    /// personal nor an enabled shared admin one). Shown regardless of role: an admin never gets
    /// a personal cap (`personalLimit` stays `nil` for them), but the account-level quota below
    /// it is still real, shared information worth always surfacing.
    var valentineQuota: ValentineQuota?
    var searchText: String = ""
    // Restored on init, saved on every change — same reasoning as `AdminRequestsViewModel`.
    var statusFilter: RequestStatus? {
        didSet { Self.persist(statusFilter) }
    }
    var isLoading = false
    var errorMessage: String?
    var isShowingCachedData = false
    var cacheUpdatedAt: Date?

    private let service: RequestsService
    private let userService: UserService
    private static let requestsCacheKey = "requests.myRequests"
    private static let quotaCacheKey = "requests.quota"
    private static let statusFilterDefaultsKey = "myRequests.statusFilter"

    init(client: APIClient) {
        self.service = RequestsService(client: client)
        self.userService = UserService(client: client)
        self.statusFilter = Self.restoredStatusFilter()
    }

    private static func restoredStatusFilter() -> RequestStatus? {
        UserDefaults.standard.string(forKey: statusFilterDefaultsKey).flatMap(RequestStatus.init(rawValue:))
    }

    private static func persist(_ statusFilter: RequestStatus?) {
        UserDefaults.standard.set(statusFilter?.rawValue, forKey: statusFilterDefaultsKey)
    }

    var filteredRequests: [BookRequest] {
        searchMatches.filter { statusFilter == nil || $0.status == statusFilter }
    }

    /// Search applied alone, ignoring `statusFilter` — lets the empty state tell "nothing
    /// matches this search at all" apart from "it matches, but the active status filter is
    /// hiding it", so it doesn't offer to create a request that already exists under a
    /// different status.
    private var searchMatches: [BookRequest] {
        requests.filter { searchText.isEmpty || $0.title.localizedCaseInsensitiveContains(searchText) || $0.author.localizedCaseInsensitiveContains(searchText) }
    }

    var searchMatchesHiddenByStatusFilter: Bool {
        statusFilter != nil && !searchText.isEmpty && !searchMatches.isEmpty && filteredRequests.isEmpty
    }

    func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            // All three fetched together (not one `await` after another) so the Valentine
            // card doesn't visibly pop in a second or two after the rest of the screen has
            // already settled — it either shows up already-resolved on the first render, or
            // (best-effort, `try?`) not at all.
            async let requestsTask = service.myRequests()
            async let quotaTask = service.quota()
            async let valentineQuotaTask: ValentineQuota? = try? await userService.valentineQuota()
            requests = try await requestsTask
            quota = try await quotaTask
            valentineQuota = await valentineQuotaTask
            isShowingCachedData = false
            OfflineCache.save(requests, key: Self.requestsCacheKey)
            if let quota { OfflineCache.save(quota, key: Self.quotaCacheKey) }
            let latest = requests
            Task { await WidgetSnapshotUpdater.update(with: latest) }
            SpotlightIndexer.reindexRequests(latest)
        } catch {
            guard loadFromCache() else {
                if let error = error as? APIError {
                    errorMessage = error.errorDescription
                } else {
                    errorMessage = error.localizedDescription
                }
                return
            }
        }
    }

    /// Falls back to the last successful load, if any — used when a fresh fetch fails (no
    /// network being the common case, but any failure gets the same treatment: stale data
    /// beats none). Returns whether a cached snapshot was actually found.
    @discardableResult
    private func loadFromCache() -> Bool {
        guard let cached = OfflineCache.load([BookRequest].self, key: Self.requestsCacheKey) else {
            return false
        }
        requests = cached.value
        quota = OfflineCache.load(RequestQuota.self, key: Self.quotaCacheKey)?.value
        isShowingCachedData = true
        cacheUpdatedAt = cached.updatedAt
        return true
    }

    func delete(_ request: BookRequest) async {
        do {
            try await service.delete(id: request.id)
            requests.removeAll { $0.id == request.id }
            OfflineCache.save(requests, key: Self.requestsCacheKey)
            SpotlightIndexer.deindexRequest(request.id)
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
