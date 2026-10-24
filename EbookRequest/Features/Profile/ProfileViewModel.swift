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
    let currentlyReading: [ReadingEntry]
    let recentlyRead: [ReadingEntry]
}

@MainActor
@Observable
final class ProfileViewModel {
    var stats: UserStats?
    var calibreEnabled = false
    var hardcoverEnabled = false
    var isLoadingStats = false
    /// Was a single `ReadingEntry?` (whichever had the most recent activity) — the card showing
    /// it was a fixed, non-scrolling `dashboardCard`, so with more than one book actually in
    /// progress the rest were simply invisible, not just harder to reach. Same shape/pattern as
    /// `recentlyRead` now (horizontal scroll, capped list) instead of a single pick.
    var currentlyReadingEntries: [ReadingEntry] = []
    var recentlyRead: [ReadingEntry] = []
    /// Cosmetic title (highest achievement tier reached) shown next to the username on the
    /// account card — best-effort, no offline cache: a missed load just leaves the badge off.
    var topTier: AchievementCategory.Tier?
    var errorMessage: String?
    var isShowingCachedData = false
    var cacheUpdatedAt: Date?
    /// Badge count on the "Auteurs suivis" card — unseen `new_author_release` notifications,
    /// derived from the same `/notifications/history` the bell screen itself uses (no dedicated
    /// server endpoint needed), same 7-day-window reasoning as `NotificationsService.unseenCount()`.
    var unseenAuthorReleasesCount = 0

    private let userService: UserService
    private let readingService: ReadingService
    private let requestsService: RequestsService
    private let notificationsService: NotificationsService
    private static let statsCacheKey = "profile.stats"
    private static let readingCacheKey = "profile.reading"

    init(client: APIClient) {
        self.userService = UserService(client: client)
        self.readingService = ReadingService(client: client)
        self.requestsService = RequestsService(client: client)
        self.notificationsService = NotificationsService(client: client)
    }

    /// Single entry point — resets the "showing cached data" flag, then loads both halves of
    /// the screen (each independently falls back to its own cache on failure).
    func load() async {
        isShowingCachedData = false
        cacheUpdatedAt = nil
        await loadStats()
        await loadReadingHighlights()
        await loadTopTier()
        await loadUnseenAuthorReleasesCount()
    }

    func loadUnseenAuthorReleasesCount() async {
        let history = (try? await notificationsService.history()) ?? []
        unseenAuthorReleasesCount = history.filter { $0.type == "new_author_release" && !$0.seen }.count
    }

    func loadTopTier() async {
        topTier = try? await userService.achievements().topTier
    }

    func loadReadingHighlights() async {
        guard let entries = try? await readingService.list() else {
            if let cached = OfflineCache.load(ProfileReadingCache.self, key: Self.readingCacheKey) {
                currentlyReadingEntries = cached.value.currentlyReading
                recentlyRead = cached.value.recentlyRead
                markShowingCache(updatedAt: cached.updatedAt)
            }
            return
        }

        currentlyReadingEntries = entries
            .filter { $0.status == .unread && $0.readingProgress > 0 }
            .sorted { lhs, rhs in Self.lastActivity(lhs) > Self.lastActivity(rhs) }
            .prefix(10)
            .map { $0 }

        recentlyRead = entries
            .filter { $0.status == .read }
            .sorted { lhs, rhs in Self.lastActivity(lhs) > Self.lastActivity(rhs) }
            .prefix(10)
            .map { $0 }

        OfflineCache.save(
            ProfileReadingCache(currentlyReading: currentlyReadingEntries, recentlyRead: recentlyRead),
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
    func updateWidgetSnapshot() async {
        // Capped the same as `WidgetSnapshotUpdater.maxBooks` — the whole-page widget is the
        // only size with room to list more than one.
        let source = Array(currentlyReadingEntries.prefix(6))
        // `ReadingEntry.thumbnail` is frequently empty or stale for a request-backed entry whose
        // cover was only set/fixed on the request *after* the entry was created — same gap
        // `ReadingLibraryViewModel.backfillMissingCovers()` works around for the Bibliothèque
        // list itself. Without this, these rows silently got no cover at all (the widget's
        // generic book-icon placeholder), unlike "prêts à lire"/"en attente", which read
        // straight from `BookRequest.thumbnail` and don't have this gap. Fetched for every
        // request-backed entry up front (one round-trip), not just ones with an empty
        // `thumbnail` — used as a retry target below whenever the direct value fails to
        // actually download, not only when it's visibly blank.
        let fallbackThumbnails = await Self.resolveLinkedThumbnails(for: source, requestsService: requestsService)

        var reading: [WidgetSnapshot.ReadingBook] = []
        for entry in source {
            var filename = await WidgetCoverSync.storeCover(id: entry.id, thumbnail: entry.thumbnail)
            if filename == nil, let fallback = fallbackThumbnails[entry.id] {
                filename = await WidgetCoverSync.storeCover(id: entry.id, thumbnail: fallback)
            }
            reading.append(.init(id: entry.id, title: entry.title, author: entry.author, progress: entry.readingProgress, coverFilename: filename))
        }

        let previous = WidgetSharedStore.loadSnapshot()
        // This writer only ever touches `currentlyReadingBooks` — `WidgetSnapshotUpdater` owns
        // `recentCompleted`/`pendingRequests`' covers, same shared directory. Keep its filenames
        // too, or this prune pass would delete covers that writer stored just moments ago.
        let keepFilenames = Set(reading.compactMap(\.coverFilename))
            .union((previous?.recentCompleted ?? []).compactMap(\.coverFilename))
            .union((previous?.pendingRequests ?? []).compactMap(\.coverFilename))
        WidgetCoverSync.pruneCovers(keeping: keepFilenames)

        let snapshot = WidgetSnapshot(
            pendingRequestsCount: stats?.pending ?? 0, updatedAt: Date(),
            pendingRequests: previous?.pendingRequests,
            currentlyReadingBooks: reading,
            recentCompleted: previous?.recentCompleted
        )
        WidgetSharedStore.save(snapshot)
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// One `myRequests()` round-trip (not one per entry), only when actually needed — mirrors
    /// `ReadingLibraryViewModel.backfillMissingCovers()`'s approach, but read-only here (doesn't
    /// also `PUT` the fix back onto the entry; this is only for the widget snapshot, not worth
    /// persisting a second mutation path for).
    private static func resolveLinkedThumbnails(for entries: [ReadingEntry], requestsService: RequestsService) async -> [String: String] {
        let linked = entries.filter { $0.linkedRequest != nil }
        guard !linked.isEmpty, let requests = try? await requestsService.myRequests() else { return [:] }
        var result: [String: String] = [:]
        for entry in linked {
            guard let requestId = entry.linkedRequest?.id,
                  let cover = requests.first(where: { $0.id == requestId })?.thumbnail, !cover.isEmpty else { continue }
            result[entry.id] = cover
        }
        return result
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
