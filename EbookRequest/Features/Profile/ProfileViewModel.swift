import Foundation
import Observation
import WidgetKit

@MainActor
@Observable
final class ProfileViewModel {
    var stats: UserStats?
    var calibreEnabled = false
    var hardcoverEnabled = false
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

    /// Feeds the home screen widget — call once `stats` and `currentlyReading` are both
    /// settled. No-op on the Lite build (no App Group, so nothing ever reads this back).
    func updateWidgetSnapshot() {
        let reading = currentlyReading.map {
            WidgetSnapshot.CurrentlyReading(title: $0.title, author: $0.author, progress: $0.readingProgress)
        }
        let snapshot = WidgetSnapshot(pendingRequestsCount: stats?.pending ?? 0, currentlyReading: reading, updatedAt: Date())
        WidgetSharedStore.save(snapshot)
        WidgetCenter.shared.reloadAllTimelines()
    }

    func loadStats() async {
        isLoadingStats = true
        defer { isLoadingStats = false }
        do {
            let result = try await userService.stats()
            stats = result.stats
            calibreEnabled = result.calibreEnabled
            hardcoverEnabled = result.hardcoverEnabled
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
