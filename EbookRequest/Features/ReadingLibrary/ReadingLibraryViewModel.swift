import Foundation
import Observation

/// Client-side-only filter for the library list — "Tous" has no server-side equivalent
/// (`ReadingStatus` only models the two real statuses, `unread`/`read`), so it's kept as its
/// own type rather than adding a fake case to `ReadingStatus` and having to handle it
/// everywhere that enum represents a real entry's status (`toggleStatus`, etc.).
enum LibraryFilter: String, CaseIterable, Identifiable, Sendable {
    case all, unread, reading, read
    var id: String { rawValue }
    var displayName: String {
        switch self {
        case .all: return "Tous"
        case .unread: return "Non lus"
        case .reading: return "En cours"
        case .read: return "Lus"
        }
    }
}

@MainActor
@Observable
final class ReadingLibraryViewModel {
    var entries: [ReadingEntry] = []
    // Restored on init, saved on every change — same reasoning as `RequestListViewModel`.
    var statusFilter: LibraryFilter = .all {
        didSet { Self.persist(statusFilter) }
    }
    var searchText: String = ""
    var isLoading = false
    var errorMessage: String?
    var isShowingCachedData = false
    var cacheUpdatedAt: Date?

    private let service: ReadingService
    private let requestsService: RequestsService
    private static let cacheKey = "reading.entries"
    private static let statusFilterDefaultsKey = "readingLibrary.statusFilter"

    init(client: APIClient) {
        self.service = ReadingService(client: client)
        self.requestsService = RequestsService(client: client)
        self.statusFilter = Self.restoredStatusFilter()
    }

    private static func restoredStatusFilter() -> LibraryFilter {
        UserDefaults.standard.string(forKey: statusFilterDefaultsKey).flatMap(LibraryFilter.init(rawValue:)) ?? .all
    }

    private static func persist(_ statusFilter: LibraryFilter) {
        UserDefaults.standard.set(statusFilter.rawValue, forKey: statusFilterDefaultsKey)
    }

    var filteredEntries: [ReadingEntry] {
        entries
            .filter { entry in
                switch statusFilter {
                case .all: return true
                // Excludes books already started (`readingProgress > 0`) — those now belong to
                // `.reading` instead, matching the web app's adjustment to avoid the two filters
                // overlapping.
                case .unread: return entry.status == .unread && entry.readingProgress <= 0
                case .reading: return entry.status != .read && entry.readingProgress > 0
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
            await backfillMissingCovers()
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

    /// An entry created from a request copies the request's cover only at creation time, so one
    /// whose cover was fixed (or first set) on the request afterwards stays blank here. The
    /// linked request is the source of truth: copy its cover over and persist it on the entry.
    private func backfillMissingCovers() async {
        let missing = entries.filter { $0.thumbnail.isEmpty && $0.linkedRequest != nil }
        guard !missing.isEmpty, let requests = try? await requestsService.myRequests() else { return }
        for entry in missing {
            guard let requestId = entry.linkedRequest?.id,
                  let cover = requests.first(where: { $0.id == requestId })?.thumbnail, !cover.isEmpty,
                  let updated = try? await service.update(id: entry.id, thumbnail: cover),
                  let index = entries.firstIndex(where: { $0.id == entry.id }) else { continue }
            entries[index] = updated.mergingLinkedRequest(from: entries[index])
        }
        OfflineCache.save(entries, key: Self.cacheKey)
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
