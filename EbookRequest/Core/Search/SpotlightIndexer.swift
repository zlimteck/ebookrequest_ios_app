// Not yet audited for Swift concurrency (same workaround as `BackgroundRefreshService.swift`'s
// `BackgroundTasks` import) — `CSSearchableItem`/its completion handlers aren't `Sendable`.
@preconcurrency import CoreSpotlight
import Foundation
import UniformTypeIdentifiers

/// Indexes the reading library into iOS's system-wide search (Spotlight) — tapping a result
/// there deep-links back into `ReadingEntryDetailView` via `Notification.Name.openReadingEntry`
/// (see `AppDelegate`/`RootView`). Kept to one domain (`readingEntry`) so `reindex(_:)` can
/// safely replace the *entire* Spotlight index with the caller's list on every call, without
/// needing to track individual additions/removals itself.
enum SpotlightIndexer {
    private static let readingDomainIdentifier = "com.ebookrequest.ios.readingEntry"
    private static let requestDomainIdentifier = "com.ebookrequest.ios.request"
    /// Prefixed onto a `BookRequest.id` before it becomes a Spotlight `uniqueIdentifier` — lets
    /// `AppDelegate`/`SceneDelegate` tell a request item apart from a reading-entry one from the
    /// identifier string alone (both are 24-char Mongo ObjectIds, so the bare id can't tell them
    /// apart on its own). Reading-entry identifiers stay bare/unprefixed for backward
    /// compatibility with items already indexed on-device by earlier app versions.
    static let requestIdentifierPrefix = "request-"

    /// Called after `ReadingLibraryViewModel.load()` with the *full*, unfiltered list — replacing
    /// the whole domain each time is only correct because callers never pass a filtered subset.
    static func reindex(_ entries: [ReadingEntry]) {
        guard CSSearchableIndex.isIndexingAvailable() else { return }
        let items = entries.map(searchableItem)
        CSSearchableIndex.default().deleteSearchableItems(withDomainIdentifiers: [readingDomainIdentifier]) { _ in
            CSSearchableIndex.default().indexSearchableItems(items)
        }
    }

    static func deindex(_ entryId: String) {
        guard CSSearchableIndex.isIndexingAvailable() else { return }
        CSSearchableIndex.default().deleteSearchableItems(withIdentifiers: [entryId])
    }

    /// Same reindex-the-whole-domain approach as `reindex(_:)` above, called after
    /// `RequestListViewModel.load()` with the full, unfiltered request list.
    static func reindexRequests(_ requests: [BookRequest]) {
        guard CSSearchableIndex.isIndexingAvailable() else { return }
        let items = requests.map(searchableItem)
        CSSearchableIndex.default().deleteSearchableItems(withDomainIdentifiers: [requestDomainIdentifier]) { _ in
            CSSearchableIndex.default().indexSearchableItems(items)
        }
    }

    static func deindexRequest(_ requestId: String) {
        guard CSSearchableIndex.isIndexingAvailable() else { return }
        CSSearchableIndex.default().deleteSearchableItems(withIdentifiers: [requestIdentifierPrefix + requestId])
    }

    private static func searchableItem(for entry: ReadingEntry) -> CSSearchableItem {
        let attributeSet = CSSearchableItemAttributeSet(contentType: .item)
        attributeSet.title = entry.title
        attributeSet.contentDescription = entry.author
        // `thumbnailURL` (not `thumbnailData`) — Spotlight fetches it lazily itself, so this
        // stays synchronous and never blocks the caller (`ReadingLibraryViewModel.load()`,
        // on `@MainActor`) on a network request.
        attributeSet.thumbnailURL = entry.thumbnail.secureImageURL
        let item = CSSearchableItem(uniqueIdentifier: entry.id, domainIdentifier: readingDomainIdentifier, attributeSet: attributeSet)
        // A week is plenty — the list is fully reindexed on every `ReadingLibraryView` load
        // anyway, so nothing is relying on items surviving longer than that unattended.
        item.expirationDate = Calendar.current.date(byAdding: .day, value: 7, to: Date())
        return item
    }

    private static func searchableItem(for request: BookRequest) -> CSSearchableItem {
        let attributeSet = CSSearchableItemAttributeSet(contentType: .item)
        attributeSet.title = request.title
        attributeSet.contentDescription = request.author
        attributeSet.thumbnailURL = request.thumbnail.secureImageURL
        let item = CSSearchableItem(
            uniqueIdentifier: requestIdentifierPrefix + request.id, domainIdentifier: requestDomainIdentifier, attributeSet: attributeSet
        )
        item.expirationDate = Calendar.current.date(byAdding: .day, value: 7, to: Date())
        return item
    }
}
