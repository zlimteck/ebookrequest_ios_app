import Foundation
import Observation
import WidgetKit

/// `OfflineCache` envelope for `stats`/`calibreEnabled`/`hardcoverEnabled` — bundled under one
/// key since they're always loaded (and shown) together.
private struct ProfileStatsCache: Codable {
    let stats: UserStats
    let calibreEnabled: Bool
    let hardcoverEnabled: Bool
}

/// `OfflineCache` envelope for the reading-highlights half of the screen — kept separate from
/// `ProfileStatsCache` since `loadStats()`/`loadReadingHighlights()` can succeed or fail
/// independently of each other.
private struct ProfileReadingCache: Codable {
    let currentlyReading: ReadingEntry?
    let recentlyRead: [ReadingEntry]
}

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
    var isShowingCachedData = false
    var cacheUpdatedAt: Date?

    private let userService: UserService
    private let readingService: ReadingService
    private static let statsCacheKey = "profile.stats"
    private static let readingCacheKey = "profile.reading"

    init(client: APIClient) {
        self.userService = UserService(client: client)
        self.readingService = ReadingService(client: client)
    }

    /// Single entry point — resets the "showing cached data" flag, then loads both halves of
    /// the screen (each independently falls back to its own cache on failure).
    func load() async {
        isShowingCachedData = false
        cacheUpdatedAt = nil
        await loadStats()
        await loadReadingHighlights()
    }

    func loadReadingHighlights() async {
        guard let entries = try? await readingService.list() else {
            if let cached = OfflineCache.load(ProfileReadingCache.self, key: Self.readingCacheKey) {
                currentlyReading = cached.value.currentlyReading
                recentlyRead = cached.value.recentlyRead
                markShowingCache(updatedAt: cached.updatedAt)
            }
            return
        }

        currentlyReading = entries
            .filter { $0.status == .unread && $0.readingProgress > 0 }
            .max { lhs, rhs in Self.lastActivity(lhs) < Self.lastActivity(rhs) }

        recentlyRead = entries
            .filter { $0.status == .read }
            .sorted { lhs, rhs in Self.lastActivity(lhs) > Self.lastActivity(rhs) }
            .prefix(10)
            .map { $0 }

        OfflineCache.save(
            ProfileReadingCache(currentlyReading: currentlyReading, recentlyRead: recentlyRead),
            key: Self.readingCacheKey
        )
    }

    /// Both halves of the screen load independently and can each fall back to their own cache —
    /// this only ever turns the flag *on* (a fresh `load()` already reset it to `false` up
    /// front), and keeps the more recent of the two cache timestamps if both fell back.
    private func markShowingCache(updatedAt: Date) {
        isShowingCachedData = true
        cacheUpdatedAt = cacheUpdatedAt.map { max($0, updatedAt) } ?? updatedAt
    }

    private static func lastActivity(_ entry: ReadingEntry) -> Date {
        entry.updatedAt ?? entry.createdAt
    }

    /// Feeds the home screen widget — call once `stats` and `currentlyReading` are both
    /// settled.
    func updateWidgetSnapshot() {
        let reading = currentlyReading.map {
            WidgetSnapshot.CurrentlyReading(title: $0.title, author: $0.author, progress: $0.readingProgress)
        }
        let snapshot = WidgetSnapshot(
            pendingRequestsCount: stats?.pending ?? 0, currentlyReading: reading, updatedAt: Date(),
            recentCompleted: WidgetSharedStore.loadSnapshot()?.recentCompleted
        )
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
            OfflineCache.save(
                ProfileStatsCache(stats: result.stats, calibreEnabled: result.calibreEnabled, hardcoverEnabled: result.hardcoverEnabled),
                key: Self.statsCacheKey
            )
        } catch {
            guard let cached = OfflineCache.load(ProfileStatsCache.self, key: Self.statsCacheKey) else {
                if let error = error as? APIError {
                    errorMessage = error.errorDescription
                } else {
                    errorMessage = error.localizedDescription
                }
                return
            }
            stats = cached.value.stats
            calibreEnabled = cached.value.calibreEnabled
            hardcoverEnabled = cached.value.hardcoverEnabled
            markShowingCache(updatedAt: cached.updatedAt)
        }
    }
}
