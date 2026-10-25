import Foundation

/// "Prochaines sorties" (issue #52, backend) — global cache of upcoming releases aggregated from
/// BnF and Hardcover, never tied to a user or a followed author (unlike `AuthorsService`'s own
/// release feed). Creating a request from an item reuses the existing `RequestsService.create`/
/// `checkDuplicate` — no dedicated endpoint for that, confirmed by the server route's own comment.
struct UpcomingReleasesService {
    let client: APIClient

    func config() async throws -> UpcomingReleasesConfig {
        try await client.send(APIEndpoint(path: "/api/upcoming-releases/config"))
    }

    func list(
        search: String = "", source: UpcomingReleaseSource? = nil, sort: UpcomingReleasesSort = .date,
        descending: Bool = false, page: Int = 1, limit: Int = 20
    ) async throws -> UpcomingReleasesResponse {
        var queryItems: [URLQueryItem] = [
            URLQueryItem(name: "sort", value: sort.rawValue),
            URLQueryItem(name: "dir", value: descending ? "desc" : "asc"),
            URLQueryItem(name: "page", value: "\(page)"),
            URLQueryItem(name: "limit", value: "\(limit)"),
        ]
        if !search.isEmpty { queryItems.append(URLQueryItem(name: "search", value: search)) }
        if let source { queryItems.append(URLQueryItem(name: "source", value: source.rawValue)) }
        return try await client.send(APIEndpoint(path: "/api/upcoming-releases", queryItems: queryItems))
    }
}
