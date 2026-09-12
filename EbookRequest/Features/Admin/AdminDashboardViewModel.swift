import Foundation
import Observation

@MainActor
@Observable
final class AdminDashboardViewModel {
    var stats: AdminStats?
    var health: ServicesHealth?
    var isLoading = false
    var isCheckingHealth = false
    var errorMessage: String?

    private let service: AdminService

    init(client: APIClient) {
        self.service = AdminService(client: client)
    }

    func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            stats = try await service.stats()
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func checkHealth() async {
        isCheckingHealth = true
        defer { isCheckingHealth = false }
        do {
            health = try await service.health()
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
