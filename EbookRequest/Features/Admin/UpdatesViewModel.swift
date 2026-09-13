import Foundation
import Observation

@MainActor
@Observable
final class UpdatesViewModel {
    var updateCheck: UpdateCheckResult?
    var releases: [Release] = []
    var isLoading = false
    var errorMessage: String?

    private let service: ReleasesService

    init(client: APIClient) {
        self.service = ReleasesService(client: client)
    }

    func load(forceUpdateCheck: Bool = false) async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            async let check = service.updateCheck(force: forceUpdateCheck)
            async let list = service.releases()
            updateCheck = try await check
            releases = try await list
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
