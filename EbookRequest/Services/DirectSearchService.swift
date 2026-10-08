import Foundation

/// "Recherche directe" — searches Valentine/Fourtoutici directly, bypassing Google Books
/// metadata search entirely. Distinct from `RequestsService`/`BooksSearchService`, and
/// deliberately open to any signed-in user server-side (unlike the equivalent admin-only
/// `/api/connectors/valentine|fourtoutici` routes, which are for manual retries).
struct DirectSearchService {
    let client: APIClient

    private struct StatusResponse: Decodable { let enabled: Bool }

    // The server answers with 200 either way, but an unreachable/misconfigured source omits
    // `results`/`matches` entirely and sends `unavailable: true` + a human-readable `error`
    // instead — both fields optional here so that shape still decodes (rather than throwing
    // a confusing decode error), with `unavailable` used below to surface the real message.
    private struct TitleModeResponse: Decodable {
        let results: [ValentineTitleResult]?
        let unavailable: Bool?
        let error: String?
    }
    private struct MatchModeResponse: Decodable {
        let matches: [ValentineMatch]?
        let unavailable: Bool?
        let error: String?
    }
    private struct ListingResponse: Decodable { let results: [ValentineListingBook] }
    private struct FourtouticiResponse: Decodable {
        let results: [FourtouticiResult]?
        let unavailable: Bool?
        let error: String?
    }
    private struct ProwlarrResponse: Decodable {
        let results: [ProwlarrResult]?
        let unavailable: Bool?
        let error: String?
    }

    func directSearchEnabled() async throws -> Bool {
        let response: StatusResponse = try await client.send(APIEndpoint(path: "/api/requests/direct-search-status"))
        return response.enabled
    }

    func valentineSourceEnabled() async throws -> Bool {
        let response: StatusResponse = try await client.send(APIEndpoint(path: "/api/requests/valentine-source-status"))
        return response.enabled
    }

    func fourtouticiSourceEnabled() async throws -> Bool {
        let response: StatusResponse = try await client.send(APIEndpoint(path: "/api/requests/fourtoutici-source-status"))
        return response.enabled
    }

    func prowlarrSourceEnabled() async throws -> Bool {
        let response: StatusResponse = try await client.send(APIEndpoint(path: "/api/requests/prowlarr-source-status"))
        return response.enabled
    }

    /// Whether the "Manuel" entry mode (fill every field by hand, no Google Books lookup
    /// required) is available. Server defaults to enabled — see `manual-mode-status`.
    func manualModeEnabled() async throws -> Bool {
        let response: StatusResponse = try await client.send(APIEndpoint(path: "/api/requests/manual-mode-status"))
        return response.enabled
    }

    func searchValentineTitles(_ query: String) async throws -> [ValentineTitleResult] {
        let endpoint = APIEndpoint(
            path: "/api/requests/direct-search",
            queryItems: [URLQueryItem(name: "mode", value: "title"), URLQueryItem(name: "q", value: query)]
        )
        let response: TitleModeResponse = try await client.send(endpoint)
        if response.unavailable == true {
            throw DirectSearchUnavailableError(message: response.error ?? "Valentine est indisponible.")
        }
        return response.results ?? []
    }

    /// `mode` is `"author"` or `"series"`.
    func searchValentineMatches(_ query: String, mode: String) async throws -> [ValentineMatch] {
        let endpoint = APIEndpoint(
            path: "/api/requests/direct-search",
            queryItems: [URLQueryItem(name: "mode", value: mode), URLQueryItem(name: "q", value: query)]
        )
        let response: MatchModeResponse = try await client.send(endpoint)
        if response.unavailable == true {
            throw DirectSearchUnavailableError(message: response.error ?? "Valentine est indisponible.")
        }
        return response.matches ?? []
    }

    /// `type` is `"author"` or `"series"`; `url` is the relative page URL from a `ValentineMatch`.
    func valentineListingBooks(type: String, url: String, name: String) async throws -> [ValentineListingBook] {
        let endpoint = APIEndpoint(
            path: "/api/requests/direct-search-books",
            queryItems: [
                URLQueryItem(name: "type", value: type),
                URLQueryItem(name: "url", value: url),
                URLQueryItem(name: "name", value: name),
            ]
        )
        let response: ListingResponse = try await client.send(endpoint)
        return response.results
    }

    func searchFourtoutici(_ query: String) async throws -> [FourtouticiResult] {
        let endpoint = APIEndpoint(path: "/api/requests/fourtoutici-search", queryItems: [URLQueryItem(name: "q", value: query)])
        let response: FourtouticiResponse = try await client.send(endpoint)
        if response.unavailable == true {
            throw DirectSearchUnavailableError(message: response.error ?? "Fourtoutici est indisponible.")
        }
        return response.results ?? []
    }

    func searchProwlarr(_ query: String) async throws -> [ProwlarrResult] {
        let endpoint = APIEndpoint(path: "/api/requests/prowlarr-search", queryItems: [URLQueryItem(name: "q", value: query)])
        let response: ProwlarrResponse = try await client.send(endpoint)
        if response.unavailable == true {
            throw DirectSearchUnavailableError(message: response.error ?? "Prowlarr est indisponible.")
        }
        return response.results ?? []
    }

    /// Creates the request and attempts the download immediately. No `format` field — the
    /// server doesn't accept one for this route (only Google Books requests carry a format).
    func directDownload(
        source: DirectDownloadSource,
        title: String,
        author: String,
        category: RequestCategory,
        selectedShelves: [String]? = nil,
        extraShelfTargets: [ExtraShelfTarget]? = nil,
        targetUserId: String? = nil
    ) async throws -> DirectDownloadResult {
        struct Payload: Encodable {
            let source: String?
            let ebookId: String?
            let fileId: String?
            let guid: String?
            let indexerId: Int?
            let downloadUrl: String?
            let title: String
            let author: String
            let category: RequestCategory
            var selectedShelves: [String]?
            var extraShelfTargets: [ExtraShelfTarget]?
            var targetUserId: String?
        }
        var payload: Payload
        switch source {
        case .valentine(let ebookId):
            payload = Payload(source: nil, ebookId: ebookId, fileId: nil, guid: nil, indexerId: nil, downloadUrl: nil, title: title, author: author, category: category)
        case .fourtoutici(let fileId):
            payload = Payload(source: "fourtoutici", ebookId: nil, fileId: fileId, guid: nil, indexerId: nil, downloadUrl: nil, title: title, author: author, category: category)
        case .prowlarr(let guid, let indexerId, let downloadUrl):
            payload = Payload(source: "prowlarr", ebookId: nil, fileId: nil, guid: guid, indexerId: indexerId, downloadUrl: downloadUrl, title: title, author: author, category: category)
        }
        payload.selectedShelves = selectedShelves
        payload.extraShelfTargets = extraShelfTargets
        payload.targetUserId = targetUserId
        let endpoint = try APIEndpoint.json("/api/requests/direct-download", method: .post, body: payload, encoder: await client.jsonEncoder)
        return try await client.send(endpoint)
    }
}

enum DirectDownloadSource {
    case valentine(ebookId: String)
    case fourtoutici(fileId: String)
    case prowlarr(guid: String, indexerId: Int, downloadUrl: String)
}

/// Thrown when a direct-search source answers 200 but flags itself unreachable/misconfigured
/// (`unavailable: true`) rather than genuinely finding nothing — kept distinct from
/// `APIError` so callers can tell "no results" apart from "the source is broken" instead of
/// both collapsing into the same empty list.
struct DirectSearchUnavailableError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}
