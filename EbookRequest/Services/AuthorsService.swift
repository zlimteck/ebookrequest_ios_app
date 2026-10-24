import Foundation

/// "Suivi d'auteurs" (issue #48, backend) — all routes under `/api/authors`. The bibliography of
/// a followed author is deliberately not duplicated here: it reuses
/// `BooksSearchService.searchByAuthor`, the same Google Books → Hardcover → Open Library cascade
/// already behind "Nouvelle demande"'s author search mode.
struct AuthorsService {
    let client: APIClient

    private struct SearchResponse: Decodable { let authors: [AuthorSearchResult] }

    func config() async throws -> AuthorFollowConfig {
        try await client.send(APIEndpoint(path: "/api/authors/config"))
    }

    func search(_ query: String) async throws -> [AuthorSearchResult] {
        let response: SearchResponse = try await client.send(
            APIEndpoint(path: "/api/authors/search", queryItems: [URLQueryItem(name: "q", value: query)])
        )
        return response.authors
    }

    private struct FollowedResponse: Decodable { let authors: [FollowedAuthor]; let config: AuthorFollowConfig }

    struct FollowedResult { let authors: [FollowedAuthor]; let config: AuthorFollowConfig }

    func followedAuthors() async throws -> FollowedResult {
        let response: FollowedResponse = try await client.send(APIEndpoint(path: "/api/authors/me/followed"))
        return FollowedResult(authors: response.authors, config: response.config)
    }

    private struct AutoRequestPayload: Encodable { let autoRequest: Bool }

    func follow(_ key: String, autoRequest: Bool) async throws {
        let endpoint = try APIEndpoint.json(
            "/api/authors/\(key)/follow", method: .post, body: AutoRequestPayload(autoRequest: autoRequest),
            encoder: await client.jsonEncoder
        )
        try await client.send(endpoint)
    }

    func updateFollow(_ key: String, autoRequest: Bool) async throws {
        let endpoint = try APIEndpoint.json(
            "/api/authors/\(key)/follow", method: .patch, body: AutoRequestPayload(autoRequest: autoRequest),
            encoder: await client.jsonEncoder
        )
        try await client.send(endpoint)
    }

    func unfollow(_ key: String) async throws {
        try await client.send(APIEndpoint(path: "/api/authors/\(key)/follow", method: .delete, contentType: nil))
    }

    func suggestions() async throws -> AuthorSuggestionsResponse {
        try await client.send(APIEndpoint(path: "/api/authors/suggestions"))
    }

    func regenerateSuggestions() async throws -> AuthorSuggestionsResponse {
        try await client.send(APIEndpoint(path: "/api/authors/suggestions/regenerate", method: .post, contentType: nil))
    }

    private struct RecentReleasesResponse: Decodable { let releases: [AuthorReleaseNotification] }

    /// `POST /api/authors/hardcover/import` — imports authors already followed on the user's
    /// personal Hardcover account, same response shape as `HardcoverService.importLibrary()`
    /// (`{success, message, imported, skipped}`). Only adds what's missing, mirrors
    /// `POST /api/users/hardcover/import` for the reading library.
    func importFollowedFromHardcover() async throws -> HardcoverImportResult {
        try await client.send(APIEndpoint(path: "/api/authors/hardcover/import", method: .post, contentType: nil))
    }

    func recentReleases() async throws -> [AuthorReleaseNotification] {
        let response: RecentReleasesResponse = try await client.send(APIEndpoint(path: "/api/authors/recent-releases"))
        return response.releases
    }
}
