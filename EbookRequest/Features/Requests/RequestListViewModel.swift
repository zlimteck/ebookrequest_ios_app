import Foundation
import Observation

@MainActor
@Observable
final class RequestListViewModel {
    var requests: [BookRequest] = []
    var quota: RequestQuota?
    var searchText: String = ""
    var statusFilter: RequestStatus?
    var isLoading = false
    var errorMessage: String?

    private let service: RequestsService

    init(client: APIClient) {
        self.service = RequestsService(client: client)
    }

    var filteredRequests: [BookRequest] {
        requests
            .filter { statusFilter == nil || $0.status == statusFilter }
            .filter { searchText.isEmpty || $0.title.localizedCaseInsensitiveContains(searchText) || $0.author.localizedCaseInsensitiveContains(searchText) }
    }

    func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            async let requestsTask = service.myRequests()
            async let quotaTask = service.quota()
            requests = try await requestsTask
            quota = try await quotaTask
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func delete(_ request: BookRequest) async {
        do {
            try await service.delete(id: request.id)
            requests.removeAll { $0.id == request.id }
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
