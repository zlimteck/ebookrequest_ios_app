import Foundation
import Observation

@MainActor
@Observable
final class ProfileViewModel {
    var stats: UserStats?
    var isLoadingStats = false
    var currentlyReading: ReadingEntry?
    var recentlyRead: [ReadingEntry] = []
    var errorMessage: String?

    private let userService: UserService
    private let readingService: ReadingService

    init(client: APIClient) {
        self.userService = UserService(client: client)
        self.readingService = ReadingService(client: client)
    }

    func loadReadingHighlights() async {
        guard let entries = try? await readingService.list() else { return }

        currentlyReading = entries
            .filter { $0.status == .unread && $0.readingProgress > 0 }
            .max { lhs, rhs in Self.lastActivity(lhs) < Self.lastActivity(rhs) }

        recentlyRead = entries
            .filter { $0.status == .read }
            .sorted { lhs, rhs in Self.lastActivity(lhs) > Self.lastActivity(rhs) }
            .prefix(10)
            .map { $0 }
    }

    private static func lastActivity(_ entry: ReadingEntry) -> Date {
        entry.updatedAt ?? entry.createdAt
    }

    func loadStats() async {
        isLoadingStats = true
        defer { isLoadingStats = false }
        do {
            stats = try await userService.stats()
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
