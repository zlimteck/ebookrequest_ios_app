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
    private static let statusFilterDefaultsKey = "adminRequests.statusFilter"

    init(client: APIClient) {
        self.service = AdminService(client: client)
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
}
