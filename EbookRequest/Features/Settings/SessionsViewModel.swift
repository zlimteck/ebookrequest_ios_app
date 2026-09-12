import Foundation
import Observation

@MainActor
@Observable
final class SessionsViewModel {
    var sessions: [UserSession] = []
    var isLoading = false
    var isRevokingAll = false
    var errorMessage: String?

    private let service: SessionsService

    init(client: APIClient) {
        self.service = SessionsService(client: client)
    }

    func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            sessions = try await service.list()
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func revoke(_ session: UserSession) async {
        do {
            try await service.revoke(id: session.id)
            sessions.removeAll { $0.id == session.id }
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func revokeAll() async {
        isRevokingAll = true
        errorMessage = nil
        defer { isRevokingAll = false }
        do {
            try await service.revokeAll()
            sessions.removeAll { !$0.isCurrent }
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
