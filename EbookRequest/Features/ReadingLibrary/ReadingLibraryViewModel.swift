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

/// Client-side sort — the server always returns entries newest-first (`createdAt: -1`), which
/// made sense as a plain activity feed but gets harder to scan once the library has more than a
/// handful of books. Alphabetical is the default now (the user's own call: a shelf you're meant
/// to actually find something on reads better sorted by title than by "whenever I added it").
enum LibrarySort: String, CaseIterable, Identifiable, Sendable {
    case title, recent
    var id: String { rawValue }
    var displayName: String {
        switch self {
        case .title: return "Ordre alphabétique"
        case .recent: return "Ajout récent"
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
    var sortOption: LibrarySort = .title {
        didSet { Self.persistSort(sortOption) }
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
    private static let sortDefaultsKey = "readingLibrary.sortOption"

    init(client: APIClient) {
        self.service = ReadingService(client: client)
        self.requestsService = RequestsService(client: client)
        self.statusFilter = Self.restoredStatusFilter()
        self.sortOption = Self.restoredSort()
    }

    private static func restoredStatusFilter() -> LibraryFilter {
        UserDefaults.standard.string(forKey: statusFilterDefaultsKey).flatMap(LibraryFilter.init(rawValue:)) ?? .all
    }

    private static func persist(_ statusFilter: LibraryFilter) {
        UserDefaults.standard.set(statusFilter.rawValue, forKey: statusFilterDefaultsKey)
    }

    /// Defaults to `.title` for a brand new install/first launch — only a value explicitly
    /// written by a *previous* choice (including `.recent`, picked on purpose) overrides it.
    private static func restoredSort() -> LibrarySort {
        UserDefaults.standard.string(forKey: sortDefaultsKey).flatMap(LibrarySort.init(rawValue:)) ?? .title
    }

    private static func persistSort(_ sortOption: LibrarySort) {
        UserDefaults.standard.set(sortOption.rawValue, forKey: sortDefaultsKey)
    }

    var filteredEntries: [ReadingEntry] {
        searchMatches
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
            .sorted { lhs, rhs in
                switch sortOption {
                case .title:
                    return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
                case .recent:
                    // Matches the server's own default order (`createdAt: -1`) — explicit here
                    // rather than relying on `entries` never being re-sorted upstream.
                    return lhs.createdAt > rhs.createdAt
                }
            }
    }

    /// Search applied alone, ignoring `statusFilter` — same reasoning as `RequestListViewModel`:
    /// lets the empty state tell "nothing in the library matches this search" apart from "it
    /// matches, but the active status filter is hiding it", instead of a generic message either
    /// way (user feedback on the equivalent Demandes bug: "le texte est faux car on a déjà fait
    /// des demandes juste pas pour ce livre là" — same trap here with entries instead of requests).
    private var searchMatches: [ReadingEntry] {
        entries.filter { searchText.isEmpty || $0.title.localizedCaseInsensitiveContains(searchText) || $0.author.localizedCaseInsensitiveContains(searchText) }
    }

    var searchMatchesHiddenByStatusFilter: Bool {
        statusFilter != .all && !searchText.isEmpty && !searchMatches.isEmpty && filteredEntries.isEmpty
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
