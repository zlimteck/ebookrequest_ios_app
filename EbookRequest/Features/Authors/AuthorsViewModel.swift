import Foundation
import Observation

@MainActor
@Observable
final class AuthorsViewModel {
    var config: AuthorFollowConfig?
    var followed: [FollowedAuthor] = []
    var suggestions: [AuthorSuggestion] = []
    var recentReleases: [AuthorReleaseNotification] = []

    var searchQuery = ""
    var searchResults: [AuthorSearchResult] = []
    var isSearching = false

    var isLoading = false
    var isRegenerating = false
    var errorMessage: String?
    /// Per-author key, so following one author doesn't disable every other row's button too.
    var pendingKeys: Set<String> = []

    var regenerationsUsed = 0
    var regenerationsMax = 3
    var regenerationsRemaining = 3

    private var hasLoaded = false
    private var searchTask: Task<Void, Never>?
    private let service: AuthorsService

    init(client: APIClient) {
        self.service = AuthorsService(client: client)
    }

    var isEnabled: Bool { config?.enabled ?? true }
    var followedKeys: Set<String> { Set(followed.map(\.openLibraryKey)) }

    func loadIfNeeded() async {
        guard !hasLoaded else { return }
        await load()
    }

    func load() async {
        isLoading = true
        errorMessage = nil
        defer {
            isLoading = false
            hasLoaded = true
        }
        do {
            let result = try await service.followedAuthors()
            followed = result.authors
            config = result.config
            guard result.config.enabled else { return }
            async let suggestionsResult = service.suggestions()
            async let releasesResult = service.recentReleases()
            apply(try await suggestionsResult)
            recentReleases = (try? await releasesResult) ?? []
            await WidgetSnapshotUpdater.updateAuthorReleases(recentReleases)
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Debounced like `GlobalSearchViewModel` — fires 300ms after the user stops typing rather
    /// than on every keystroke.
    func scheduleSearch() {
        searchTask?.cancel()
        let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard query.count >= 2 else {
            searchResults = []
            return
        }
        searchTask = Task {
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            await runSearch(query)
        }
    }

    private func runSearch(_ query: String) async {
        isSearching = true
        defer { isSearching = false }
        searchResults = (try? await service.search(query)) ?? []
    }

    func follow(_ key: String) async {
        pendingKeys.insert(key)
        defer { pendingKeys.remove(key) }
        do {
            try await service.follow(key, autoRequest: false)
            await load()
            searchResults.removeAll { $0.openLibraryKey == key }
            suggestions.removeAll { $0.openLibraryKey == key }
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func unfollow(_ author: FollowedAuthor) async {
        pendingKeys.insert(author.openLibraryKey)
        defer { pendingKeys.remove(author.openLibraryKey) }
        do {
            try await service.unfollow(author.openLibraryKey)
            followed.removeAll { $0.openLibraryKey == author.openLibraryKey }
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func setAutoRequest(_ enabled: Bool, for author: FollowedAuthor) async {
        guard let index = followed.firstIndex(where: { $0.openLibraryKey == author.openLibraryKey }) else { return }
        let previous = followed[index].autoRequest
        followed[index].autoRequest = enabled
        do {
            try await service.updateFollow(author.openLibraryKey, autoRequest: enabled)
        } catch {
            // Best-effort revert — a toggle that silently fails to persist is worse than one
            // that visibly snaps back, same reasoning as other inline toggles in this app.
            followed[index].autoRequest = previous
        }
    }

    var canRegenerate: Bool { regenerationsRemaining > 0 && !isRegenerating }

    func regenerateSuggestions() async {
        guard canRegenerate else { return }
        isRegenerating = true
        defer { isRegenerating = false }
        do {
            apply(try await service.regenerateSuggestions())
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func apply(_ response: AuthorSuggestionsResponse) {
        suggestions = response.suggestions
        if let used = response.regenerationsUsed { regenerationsUsed = used }
        if let max = response.regenerationsMax { regenerationsMax = max }
        if let remaining = response.regenerationsRemaining { regenerationsRemaining = remaining }
    }
}
