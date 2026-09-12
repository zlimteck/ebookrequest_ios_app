import Foundation
import Observation

@MainActor
@Observable
final class TrendingViewModel {
    var category: TrendingCategory = .all
    var books: [TrendingBook] = []
    var isLoading = false
    var errorMessage: String?

    private let service: TrendingService

    init(client: APIClient) {
        self.service = TrendingService(client: client)
    }

    func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            books = try await service.monthly(category: category)
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
