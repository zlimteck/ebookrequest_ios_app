import Foundation
import Observation

@MainActor
@Observable
final class ActivityViewModel {
    /// Appended to across pages (not replaced) for infinite scroll — `reload()` is the one place
    /// that resets it.
    var items: [ActivityItem] = []
    var stats: ActivityStats?
    var isEnabled = true
    var categoryFilter: RequestCategory?
    var isLoading = false
    var isLoadingMore = false
    var errorMessage: String?

    private var page = 1
    private var pages = 1
    private let service: RequestsService
    /// Matches the web app's own per-device split (`window.innerWidth <= 480 ? 12 : 24`) — no
    /// window width on iOS, but the same reasoning (don't make a small screen scroll forever
    /// through one page) applies, so this picks the phone-sized limit unconditionally; an iPad
    /// just fetches a little more often.
    private let pageSize = 12

    var hasMorePages: Bool { page < pages }

    init(client: APIClient) {
        self.service = RequestsService(client: client)
    }

    /// Resets to page 1 and clears accumulated items — used for the initial load and whenever
    /// the category filter changes, since a filtered result set has its own page count.
    func reload() async {
        page = 1
        items = []
        await load()
    }

    private func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            let response = try await service.activity(page: page, limit: pageSize, category: categoryFilter)
            isEnabled = response.enabled
            items.append(contentsOf: response.items)
            stats = response.stats
            pages = max(response.pages, 1)
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Called from the grid's `.onAppear` on each card — fetches the next page once the user
    /// scrolls near the end of what's already loaded. Matches the "infinite scroll" convention
    /// most iOS feeds use instead of page-number navigation (App Store, Photos, …).
    func loadMoreIfNeeded(currentItem item: ActivityItem) async {
        // Triggers a few cards before the actual last one, so the next page is likely already
        // in by the time the user reaches the bottom, instead of visibly popping in.
        guard let index = items.firstIndex(where: { $0.id == item.id }), index >= items.count - 4 else { return }
        guard hasMorePages, !isLoading, !isLoadingMore else { return }
        isLoadingMore = true
        page += 1
        await load()
        isLoadingMore = false
    }
}
