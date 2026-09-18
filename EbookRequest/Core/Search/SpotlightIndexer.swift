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
    private static let domainIdentifier = "com.ebookrequest.ios.readingEntry"

    /// Called after `ReadingLibraryViewModel.load()` with the *full*, unfiltered list — replacing
    /// the whole domain each time is only correct because callers never pass a filtered subset.
    static func reindex(_ entries: [ReadingEntry]) {
        guard CSSearchableIndex.isIndexingAvailable() else { return }
        let items = entries.map(searchableItem)
        CSSearchableIndex.default().deleteSearchableItems(withDomainIdentifiers: [domainIdentifier]) { _ in
            CSSearchableIndex.default().indexSearchableItems(items)
        }
    }

    static func deindex(_ entryId: String) {
        guard CSSearchableIndex.isIndexingAvailable() else { return }
        CSSearchableIndex.default().deleteSearchableItems(withIdentifiers: [entryId])
    }

    private static func searchableItem(for entry: ReadingEntry) -> CSSearchableItem {
        let attributeSet = CSSearchableItemAttributeSet(contentType: .item)
        attributeSet.title = entry.title
        attributeSet.contentDescription = entry.author
        // `thumbnailURL` (not `thumbnailData`) — Spotlight fetches it lazily itself, so this
        // stays synchronous and never blocks the caller (`ReadingLibraryViewModel.load()`,
        // on `@MainActor`) on a network request.
        attributeSet.thumbnailURL = entry.thumbnail.secureImageURL
        let item = CSSearchableItem(uniqueIdentifier: entry.id, domainIdentifier: domainIdentifier, attributeSet: attributeSet)
        // A week is plenty — the list is fully reindexed on every `ReadingLibraryView` load
        // anyway, so nothing is relying on items surviving longer than that unattended.
        item.expirationDate = Calendar.current.date(byAdding: .day, value: 7, to: Date())
        return item
    }
}
