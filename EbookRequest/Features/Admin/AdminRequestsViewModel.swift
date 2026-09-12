import Foundation
import Observation

@MainActor
@Observable
final class AdminRequestsViewModel {
    var requests: [BookRequest] = []
    var statusFilter: RequestStatus?
    var searchText: String = ""
    var isLoading = false
    var errorMessage: String?

    private let service: AdminService

    init(client: APIClient) {
        self.service = AdminService(client: client)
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
