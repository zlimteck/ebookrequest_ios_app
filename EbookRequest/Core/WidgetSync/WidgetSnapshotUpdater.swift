import Foundation
import WidgetKit

/// Keeps the widget's "latest completed books" and "pending requests" in step with the requests
/// list — called after every successful load of Mes demandes, since that's the screen that knows
/// about both. Merges into the existing snapshot rather than replacing it: the reading-progress
/// half is still written by `ProfileViewModel`.
enum WidgetSnapshotUpdater {
    /// Was 3 — raised so the new whole-page widget (`.systemExtraLargePortrait`, iOS 27+) has
    /// more than the 2-3 the cramped medium/large sizes ever show at once to actually list.
    private static let maxBooks = 6
    private static let maxPending = 10

    static func update(with requests: [BookRequest]) async {
        let completed = requests
            .filter { $0.status == .completed && $0.hasDownloadableContent }
            .sorted { ($0.completedAt ?? $0.createdAt) > ($1.completedAt ?? $1.createdAt) }
            .prefix(maxBooks)

        var books: [WidgetSnapshot.CompletedBook] = []
        for request in completed {
            let filename = await WidgetCoverSync.storeCover(id: request.id, thumbnail: request.thumbnail)
            books.append(.init(id: request.id, title: request.title, author: request.author, coverFilename: filename))
        }

        let pendingSource = requests
            .filter { $0.status == .pending }
            .sorted { $0.createdAt > $1.createdAt }
            .prefix(maxPending)

        var pending: [WidgetSnapshot.PendingRequest] = []
        for request in pendingSource {
            let filename = await WidgetCoverSync.storeCover(id: request.id, thumbnail: request.thumbnail)
            pending.append(.init(id: request.id, title: request.title, author: request.author, coverFilename: filename))
        }

        let previous = WidgetSharedStore.loadSnapshot()
        // This writer only ever touches `recentCompleted`/`pendingRequests` — `ProfileViewModel`
        // owns `currentlyReadingBooks`' covers, which live in the very same shared directory.
        // Pruning here must keep its filenames too, or the next prune pass would delete covers
        // that writer stored just moments ago.
        let keepFilenames = Set(books.compactMap(\.coverFilename))
            .union(pending.compactMap(\.coverFilename))
            .union((previous?.currentlyReadingBooks ?? []).compactMap(\.coverFilename))
        WidgetCoverSync.pruneCovers(keeping: keepFilenames)

        let snapshot = WidgetSnapshot(
            pendingRequestsCount: requests.filter { $0.status == .pending }.count,
            updatedAt: Date(),
            pendingRequests: pending,
            currentlyReadingBooks: previous?.currentlyReadingBooks,
            recentCompleted: books
        )
        WidgetSharedStore.save(snapshot)
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// Mirrors `update(with:)` above but for the "Auteurs suivis" widget — called from
    /// `AuthorsViewModel.load()`, since that's the screen that already fetches recent releases.
    /// Merges into the existing snapshot rather than replacing it, same reasoning as every other
    /// slice here.
    static func updateAuthorReleases(_ releases: [AuthorReleaseNotification]) async {
        let rows = releases.prefix(5).map { WidgetSnapshot.AuthorRelease(id: $0.id, title: $0.title, author: $0.author) }
        let previous = WidgetSharedStore.loadSnapshot()
        let snapshot = WidgetSnapshot(
            pendingRequestsCount: previous?.pendingRequestsCount ?? 0,
            updatedAt: Date(),
            pendingRequests: previous?.pendingRequests,
            currentlyReadingBooks: previous?.currentlyReadingBooks,
            recentCompleted: previous?.recentCompleted,
            recentAuthorReleases: Array(rows)
        )
        WidgetSharedStore.save(snapshot)
        WidgetCenter.shared.reloadAllTimelines()
    }
}
