import Foundation
import Observation

@MainActor
@Observable
final class ShareViewModel {
    var title = ""
    var author = ""
    var link = ""
    var thumbnail: String?
    var bookDescription: String?
    var pageCount: Int?
    var publishedDate: String?
    var candidates: [GoogleBookResult] = []
    var appliedCandidateId: String?
    var isMatching = false
    var isSubmitting = false
    var isSubmitted = false
    var errorMessage: String?

    /// `false` when no session was found in the shared Keychain group — the user needs to open
    /// the main app and sign in at least once before the extension has anything to authenticate
    /// with (there's no login UI here, on purpose: this is a quick-add shortcut, not a second
    /// place to manage credentials).
    private(set) var isAuthenticated = true

    private let client = APIClient()
    private let credentialsStore = CredentialsStore()

    var canSubmit: Bool {
        isAuthenticated
            && !title.trimmingCharacters(in: .whitespaces).isEmpty
            && !author.trimmingCharacters(in: .whitespaces).isEmpty
            && !isSubmitting
    }

    func prepare() async {
        guard let credentials = credentialsStore.load() else {
            isAuthenticated = false
            return
        }
        await client.configure(baseURL: credentials.serverURL, accessToken: credentials.accessToken)
    }

    /// The share sheet never hands over a clean title or an author, only whatever text the
    /// source app or page put there (retailer names, format labels...). So: prefer an exact ISBN
    /// found in the URL/text, otherwise search the catalogue (Google Books, with the server's
    /// own Hardcover fallback) with a cleaned-up title and take the best-ranked match. Stays
    /// silent on failure since every field remains editable.
    func matchSharedContent(rawText: String, link: String) async {
        let cleaned = CatalogQueryNormalizer.cleanedTitle(rawText)
        if title.trimmingCharacters(in: .whitespaces).isEmpty || title == rawText { title = cleaned }
        guard isAuthenticated else { return }

        isMatching = true
        defer { isMatching = false }
        let service = BooksSearchService(client: client)

        if let isbn = CatalogQueryNormalizer.isbn(in: [link, rawText]),
           let results = try? await service.search(query: isbn), let first = results.first {
            candidates = results
            apply(first)
            return
        }
        await search(query: cleaned, service: service)
    }

    /// Explicit re-search from the title field (user edited it and pressed return).
    func searchFromTitleField() async {
        let query = title.trimmingCharacters(in: .whitespaces)
        guard isAuthenticated, !query.isEmpty else { return }
        isMatching = true
        defer { isMatching = false }
        await search(query: query, service: BooksSearchService(client: client))
    }

    private func search(query: String, service: BooksSearchService) async {
        guard !query.isEmpty, let results = try? await service.search(query: query), !results.isEmpty else { return }
        let ranked = results
            .map { ($0, CatalogQueryNormalizer.score(shared: query, title: $0.volumeInfo.title, authors: $0.volumeInfo.authors ?? [])) }
            .sorted { $0.1 > $1.1 }
        candidates = Array(ranked.prefix(6).map(\.0))
        if let best = ranked.first, best.1 >= CatalogQueryNormalizer.confidentScore {
            apply(best.0)
        }
    }

    func apply(_ candidate: GoogleBookResult) {
        let info = candidate.volumeInfo
        title = info.title
        if !candidate.authorsText.isEmpty { author = candidate.authorsText }
        thumbnail = info.imageLinks?.thumbnail
        bookDescription = info.description
        pageCount = info.pageCount
        publishedDate = info.publishedDate
        appliedCandidateId = candidate.id
    }

    func submit() async {
        guard canSubmit else { return }
        isSubmitting = true
        errorMessage = nil
        defer { isSubmitting = false }

        let payload = NewRequestPayload(
            title: title.trimmingCharacters(in: .whitespaces),
            author: author.trimmingCharacters(in: .whitespaces),
            link: link.trimmingCharacters(in: .whitespacesAndNewlines),
            thumbnail: thumbnail,
            description: bookDescription,
            pageCount: pageCount,
            publishedDate: publishedDate,
            format: .unspecified,
            category: .ebook
        )
        do {
            try await RequestsService(client: client).create(payload)
            isSubmitted = true
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
