import Foundation

struct TrendingService {
    let client: APIClient

    private struct Response: Decodable { let success: Bool; let data: [TrendingBook]; let category: String }

    /// Server caches each category for 24h (memory + persisted in Mongo), so this is cheap
    /// to call — no need for the client to cache it separately.
    func monthly(category: TrendingCategory) async throws -> [TrendingBook] {
        let endpoint = APIEndpoint(path: "/api/trending/monthly", queryItems: [URLQueryItem(name: "category", value: category.rawValue)])
        let response: Response = try await client.send(endpoint)
        return response.data
    }
}
