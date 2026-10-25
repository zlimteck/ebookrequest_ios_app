import Foundation
import Observation

@MainActor
@Observable
final class UpcomingReleasesViewModel {
    var items: [UpcomingRelease] = []
    var sourceCounts: UpcomingReleasesResponse.SourceCounts?
    var config: UpcomingReleasesConfig?
    var isLoading = false
    var isLoadingMore = false
    var errorMessage: String?

    var searchText = "" {
        didSet { scheduleSearch() }
    }
    var sourceFilter: UpcomingReleaseSource?
    var sort: UpcomingReleasesSort = .date
    var descending = false

    /// Keyed by "title|author" (lowercased, same normalization as the server's own
    /// case-insensitive `check-duplicate` match) — filled in lazily per visible card rather than
    /// all at once, since a page can hold up to 50 items and most are never scrolled to.
    var duplicateChecks: [String: Bool] = [:]

    var isEnabled: Bool { config?.enabled ?? true }

    private var page = 1
    private var pages = 1
    private let pageSize = 20
    private var hasLoadedOnce = false
    private var searchTask: Task<Void, Never>?
    private let service: UpcomingReleasesService
    private let requestsService: RequestsService

    init(client: APIClient) {
        self.service = UpcomingReleasesService(client: client)
        self.requestsService = RequestsService(client: client)
    }

    var hasMorePages: Bool { page < pages }

    func loadIfNeeded() async {
        guard !hasLoadedOnce else { return }
        await reload()
    }

    func reload() async {
        page = 1
        items = []
        duplicateChecks = [:]
        await load()
    }

    private func load() async {
        isLoading = page == 1
        errorMessage = nil
        defer {
            isLoading = false
            hasLoadedOnce = true
        }
        do {
            let configResult = try await service.config()
            config = configResult
            guard configResult.enabled else { return }
            let response = try await service.list(
                search: searchText.trimmingCharacters(in: .whitespacesAndNewlines),
                source: sourceFilter, sort: sort, descending: descending, page: page, limit: pageSize
            )
            items.append(contentsOf: response.items)
            sourceCounts = response.sourceCounts
            pages = max(response.pages, 1)
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Debounced, mirrors `AuthorsViewModel.scheduleSearch()` — fires 300ms after the user stops
    /// typing, resetting to page 1 since a new search text has its own page count.
    private func scheduleSearch() {
        searchTask?.cancel()
        searchTask = Task {
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            await reload()
        }
    }

    func applyFilters() {
        Task { await reload() }
    }

    func loadMoreIfNeeded(currentItem item: UpcomingRelease) async {
        guard let index = items.firstIndex(where: { $0.id == item.id }), index >= items.count - 4 else { return }
        guard hasMorePages, !isLoading, !isLoadingMore else { return }
        isLoadingMore = true
        page += 1
        await load()
        isLoadingMore = false
    }

    private static func duplicateKey(title: String, author: String) -> String {
        "\(title.lowercased())|\(author.lowercased())"
    }

    /// Fire-and-forget, called from each card's `.task` — matches the web's "bouton Demander
    /// désactivé si déjà dans les demandes" convention.
    func checkDuplicateIfNeeded(_ release: UpcomingRelease) async {
        let key = Self.duplicateKey(title: release.title, author: release.author)
        guard duplicateChecks[key] == nil else { return }
        guard let result = try? await requestsService.checkDuplicate(title: release.title, author: release.author) else { return }
        duplicateChecks[key] = result.duplicate
    }

    func isDuplicate(_ release: UpcomingRelease) -> Bool {
        duplicateChecks[Self.duplicateKey(title: release.title, author: release.author)] ?? false
    }
}
