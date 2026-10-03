import Foundation
import Observation

@MainActor
@Observable
final class AdminRequestsViewModel {
    var requests: [BookRequest] = []
    // Restored on init, saved on every change — a filter picked once tends to stay picked
    // ("je ne veux voir que les en attente") rather than reset to "Toutes" every time the
    // screen is reopened.
    var statusFilter: RequestStatus? {
        didSet { Self.persist(statusFilter) }
    }
    var searchText: String = ""
    var isLoading = false
    var errorMessage: String?

    private let service: AdminService
    private let requestsService: RequestsService
    private static let statusFilterDefaultsKey = "adminRequests.statusFilter"

    init(client: APIClient) {
        self.service = AdminService(client: client)
        self.requestsService = RequestsService(client: client)
        self.statusFilter = Self.restoredStatusFilter()
    }

    private static func restoredStatusFilter() -> RequestStatus? {
        UserDefaults.standard.string(forKey: statusFilterDefaultsKey).flatMap(RequestStatus.init(rawValue:))
    }

    private static func persist(_ statusFilter: RequestStatus?) {
        UserDefaults.standard.set(statusFilter?.rawValue, forKey: statusFilterDefaultsKey)
    }

    var filteredRequests: [BookRequest] {
        requests.filter {
            searchText.isEmpty
                || $0.title.localizedCaseInsensitiveContains(searchText)
                || $0.author.localizedCaseInsensitiveContains(searchText)
                || $0.username.localizedCaseInsensitiveContains(searchText)
        }
    }

    func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            requests = try await service.allRequests(status: statusFilter)
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Reachable by swipe on any row regardless of status — the server already lifts the
    /// pending/canceled-only restriction it applies to a regular user for an admin caller (see
    /// `AdminRequestDetailViewModel.delete()`'s doc comment for the same reasoning; this reuses
    /// the identical `DELETE /api/requests/:id`). Removes the row immediately on success rather
    /// than waiting on a full `load()` round-trip.
    func delete(_ request: BookRequest) async {
        do {
            try await requestsService.delete(id: request.id)
            requests.removeAll { $0.id == request.id }
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
