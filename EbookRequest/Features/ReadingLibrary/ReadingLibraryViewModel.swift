import Foundation
import Observation

/// Client-side-only filter for the library list — "Tous" has no server-side equivalent
/// (`ReadingStatus` only models the two real statuses, `unread`/`read`), so it's kept as its
/// own type rather than adding a fake case to `ReadingStatus` and having to handle it
/// everywhere that enum represents a real entry's status (`toggleStatus`, etc.).
enum LibraryFilter: String, CaseIterable, Identifiable, Sendable {
    case all, unread, read
    var id: String { rawValue }
    var displayName: String {
        switch self {
        case .all: return "Tous"
        case .unread: return "Non lus"
        case .read: return "Lus"
        }
    }
}

@MainActor
@Observable
final class ReadingLibraryViewModel {
    var entries: [ReadingEntry] = []
    var statusFilter: LibraryFilter = .all
    var searchText: String = ""
    var isLoading = false
    var errorMessage: String?
    var isShowingCachedData = false
    var cacheUpdatedAt: Date?

    private let service: ReadingService
    private static let cacheKey = "reading.entries"

    init(client: APIClient) {
        self.service = ReadingService(client: client)
    }

    var filteredEntries: [ReadingEntry] {
        entries
            .filter { entry in
                switch statusFilter {
                case .all: return true
                case .unread: return entry.status == .unread
                case .read: return entry.status == .read
                }
            }
            .filter { searchText.isEmpty || $0.title.localizedCaseInsensitiveContains(searchText) || $0.author.localizedCaseInsensitiveContains(searchText) }
    }

    func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            entries = try await service.list()
            isShowingCachedData = false
            OfflineCache.save(entries, key: Self.cacheKey)
            SpotlightIndexer.reindex(entries)
        } catch {
            guard let cached = OfflineCache.load([ReadingEntry].self, key: Self.cacheKey) else {
                if let error = error as? APIError {
                    errorMessage = error.errorDescription
                } else {
                    errorMessage = error.localizedDescription
                }
                return
            }
            entries = cached.value
            isShowingCachedData = true
            cacheUpdatedAt = cached.updatedAt
        }
    }

    func toggleStatus(_ entry: ReadingEntry) async {
        let newStatus: ReadingStatus = entry.status == .unread ? .read : .unread
        await apply(entry: entry) { try await service.update(id: entry.id, status: newStatus) }
    }

    func delete(_ entry: ReadingEntry) async {
        do {
            try await service.delete(id: entry.id)
            entries.removeAll { $0.id == entry.id }
            OfflineCache.save(entries, key: Self.cacheKey)
            SpotlightIndexer.deindex(entry.id)
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func update(_ entry: ReadingEntry, rating: Int? = nil, readingProgress: Int? = nil, notes: String? = nil) async {
        await apply(entry: entry) {
            try await service.update(id: entry.id, rating: rating, readingProgress: readingProgress, notes: notes)
        }
    }

    private func apply(entry: ReadingEntry, _ operation: () async throws -> ReadingEntry) async {
        do {
            let updated = try await operation()
            if let index = entries.firstIndex(where: { $0.id == entry.id }) {
                entries[index] = updated.mergingLinkedRequest(from: entries[index])
                OfflineCache.save(entries, key: Self.cacheKey)
            }
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
