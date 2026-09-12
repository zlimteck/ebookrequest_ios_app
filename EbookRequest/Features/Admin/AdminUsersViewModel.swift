import Foundation
import Observation

@MainActor
@Observable
final class AdminUsersViewModel {
    var users: [AdminUser] = []
    var searchText: String = ""
    var isLoading = false
    var errorMessage: String?

    private let service: AdminUsersService

    init(client: APIClient) {
        self.service = AdminUsersService(client: client)
    }

    var filteredUsers: [AdminUser] {
        users.filter {
            searchText.isEmpty
                || $0.username.localizedCaseInsensitiveContains(searchText)
                || ($0.email ?? "").localizedCaseInsensitiveContains(searchText)
        }
    }

    func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            users = try await service.list()
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func toggleActive(_ user: AdminUser) async {
        do {
            let isActive = try await service.toggleActive(id: user.id)
            if let index = users.firstIndex(where: { $0.id == user.id }) {
                users[index].isActive = isActive
            }
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func delete(_ user: AdminUser) async {
        do {
            try await service.delete(id: user.id)
            users.removeAll { $0.id == user.id }
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
