import Foundation

/// Admin-only manual search across the direct-download connectors (Valentine, Anna's Archive,
/// LibGen, Fourtoutici), and the matching "download this result and complete the request"
/// actions — the iOS counterpart of the web admin's "Rechercher sur les connecteurs" modal.
/// Also searches Ultim-Zone, a search-only forum connector with no download action of its own
/// (see `searchUltimZone`).
struct ConnectorsSearchService {
    let client: APIClient

    func valentineQuota() async throws -> ConnectorValentineQuota {
        try await client.send(APIEndpoint(path: "/api/connectors/valentine/quota"))
    }

    func searchValentine(query: String) async throws -> ConnectorSearchResponse<AdminValentineSearchResult> {
        try await client.send(APIEndpoint(path: "/api/connectors/valentine/search", queryItems: [URLQueryItem(name: "q", value: query)]))
    }

    func searchAnnasArchive(query: String) async throws -> ConnectorSearchResponse<AdminMirrorSearchResult> {
        try await client.send(APIEndpoint(path: "/api/connectors/annasarchive/search", queryItems: [URLQueryItem(name: "q", value: query)]))
    }

    func searchLibgen(query: String) async throws -> ConnectorSearchResponse<AdminMirrorSearchResult> {
        try await client.send(APIEndpoint(path: "/api/connectors/libgen/search", queryItems: [URLQueryItem(name: "q", value: query)]))
    }

    func searchFourtoutici(query: String) async throws -> ConnectorSearchResponse<AdminFourtouticiSearchResult> {
        try await client.send(APIEndpoint(path: "/api/connectors/fourtoutici/search", queryItems: [URLQueryItem(name: "q", value: query)]))
    }

    func searchUltimZone(query: String) async throws -> ConnectorSearchResponse<AdminUltimZoneSearchResult> {
        try await client.send(APIEndpoint(path: "/api/connectors/ultimzone/search", queryItems: [URLQueryItem(name: "q", value: query)]))
    }

    func downloadFromValentine(requestId: String, ebookId: String) async throws {
        struct Payload: Encodable { let requestId: String; let ebookId: String }
        let endpoint = try APIEndpoint.json(
            "/api/connectors/valentine/download-request", method: .post,
            body: Payload(requestId: requestId, ebookId: ebookId), encoder: await client.jsonEncoder
        )
        try await client.send(endpoint)
    }

    /// Also used for LibGen results — same download endpoint server-side (see
    /// `AdminMirrorSearchResult`'s doc comment).
    func downloadFromMirror(requestId: String, md5: String, format: String?) async throws {
        struct Payload: Encodable { let requestId: String; let md5: String; let format: String? }
        let endpoint = try APIEndpoint.json(
            "/api/connectors/annasarchive/download", method: .post,
            body: Payload(requestId: requestId, md5: md5, format: format), encoder: await client.jsonEncoder
        )
        try await client.send(endpoint)
    }

    func downloadFromFourtoutici(requestId: String, fileId: String) async throws {
        struct Payload: Encodable { let requestId: String; let fileId: String }
        let endpoint = try APIEndpoint.json(
            "/api/connectors/fourtoutici/download", method: .post,
            body: Payload(requestId: requestId, fileId: fileId), encoder: await client.jsonEncoder
        )
        try await client.send(endpoint)
    }
}
