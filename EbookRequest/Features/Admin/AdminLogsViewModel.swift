import Foundation
import Observation

@MainActor
@Observable
final class AdminLogsViewModel {
    enum Tab: String, CaseIterable, Identifiable {
        case system = "Système"
        case email = "Emails"
        var id: String { rawValue }
    }

    var selectedTab: Tab = .system
    var systemLogs: [AdminLogEntry] = []
    var emailLogs: [EmailLogEntry] = []
    var isLoading = false
    var errorMessage: String?

    private let service: AdminLogsService

    init(client: APIClient) {
        self.service = AdminLogsService(client: client)
    }

    func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            switch selectedTab {
            case .system:
                systemLogs = try await service.systemLogs()
            case .email:
                emailLogs = try await service.emailLogs()
            }
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
