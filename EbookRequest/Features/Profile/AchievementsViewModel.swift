import Foundation
import Observation

@MainActor
@Observable
final class AchievementsViewModel {
    var categories: [AchievementCategory] = []
    var summary: AchievementsSummary?
    var topTier: AchievementCategory.Tier?
    var streak: ActivityStreak?
    var flags: [AchievementFlag] = []
    var isLoading = false
    var errorMessage: String?

    private let service: UserService

    init(client: APIClient) {
        self.service = UserService(client: client)
    }

    /// Progressive categories (several medallions to climb through) shown before the simple
    /// boolean ones, each group in a fixed, hand-picked order — account/security first among the
    /// booleans, the "fun" ones (night owl, easter egg) last since they're the least consequential.
    private static let categoryOrder = [
        "requests", "reading", "calibreSync", "hardcoverSync", "aiBestseller", "chatbot", "streak", "tenure",
        "emailVerified", "twoFactor", "kindle", "connectors", "readingShare", "iosConnected", "iosAlpha",
        "nightOwl", "easterEgg", "found404", "activityVisited",
    ]

    func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            let response = try await service.achievements()
            categories = Self.sorted(response.categories)
            summary = response.summary
            topTier = response.topTier
            streak = response.streak
            flags = response.flags ?? []
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Unknown categories (server ships a new one before the client knows to rank it) fall back
    /// after every known one, in whatever order the server sent them — never dropped.
    private static func sorted(_ categories: [AchievementCategory]) -> [AchievementCategory] {
        categories.enumerated().sorted { lhs, rhs in
            let lhsProgressive = !lhs.element.isSimpleBoolean
            let rhsProgressive = !rhs.element.isSimpleBoolean
            if lhsProgressive != rhsProgressive { return lhsProgressive }
            let lhsRank = categoryOrder.firstIndex(of: lhs.element.id) ?? categoryOrder.count + lhs.offset
            let rhsRank = categoryOrder.firstIndex(of: rhs.element.id) ?? categoryOrder.count + rhs.offset
            return lhsRank < rhsRank
        }.map(\.element)
    }
}
