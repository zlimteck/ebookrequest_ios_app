import AppIntents
import Foundation

/// `AppEntity` wrapping a `ReadingEntry` (Bibliothèque) — lets Siri/Shortcuts resolve "which
/// book" by real title autocompletion instead of free-text dictation, and (via `IndexedEntity`)
/// makes these books show up as Spotlight/Siri proactive suggestions, the same indexing
/// mechanism `SpotlightIndexer` already uses explicitly for the in-app search, now offered to
/// the system automatically wherever this entity type is used in an intent.
struct BookEntity: AppEntity, IndexedEntity {
    let id: String
    let title: String
    let author: String
    let status: ReadingStatus
    let readingProgress: Int

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Livre"
    static let defaultQuery = BookEntityQuery()

    var displayRepresentation: DisplayRepresentation {
        let subtitle = status == .read ? "\(author) — lu" : "\(author)"
        return DisplayRepresentation(title: "\(title)", subtitle: "\(subtitle)")
    }

    init(entry: ReadingEntry) {
        id = entry.id
        title = entry.title
        author = entry.author
        status = entry.status
        readingProgress = entry.readingProgress
    }
}

struct BookEntityQuery: EntityQuery, EntityStringQuery {
    func entities(for identifiers: [BookEntity.ID]) async throws -> [BookEntity] {
        let entries = try await Self.library()
        return entries.filter { identifiers.contains($0.id) }.map(BookEntity.init)
    }

    func entities(matching string: String) async throws -> [BookEntity] {
        let entries = try await Self.library()
        return entries
            .filter { $0.title.localizedCaseInsensitiveContains(string) || $0.author.localizedCaseInsensitiveContains(string) }
            .map(BookEntity.init)
    }

    /// Offered by the system as a proactive suggestion (e.g. in the Shortcuts app's parameter
    /// picker) before the user types anything — the books actually being read right now are the
    /// most useful default, matching what the Profile screen/widget already treat as "current".
    func suggestedEntities() async throws -> [BookEntity] {
        let entries = try await Self.library()
        return entries
            .filter { $0.status == .unread && $0.readingProgress > 0 }
            .sorted { ($0.updatedAt ?? $0.createdAt) > ($1.updatedAt ?? $1.createdAt) }
            .prefix(5)
            .map(BookEntity.init)
    }

    private static func library() async throws -> [ReadingEntry] {
        guard let client = await IntentAuth.client() else { return [] }
        return try await ReadingService(client: client).list()
    }
}
