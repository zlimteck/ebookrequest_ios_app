import Foundation

struct GlobalSearchService {
    let client: APIClient

    private struct Response: Decodable { let results: GlobalSearchResults }

    func search(_ query: String) async throws -> GlobalSearchResults {
        let endpoint = APIEndpoint(path: "/api/search", queryItems: [URLQueryItem(name: "q", value: query)])
        let response: Response = try await client.send(endpoint)
        return response.results
    }
}
