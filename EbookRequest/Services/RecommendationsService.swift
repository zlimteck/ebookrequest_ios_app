import Foundation

struct RecommendationsService {
    let client: APIClient

    func fetch(limit: Int = 5) async throws -> RecommendationsResponse {
        try await client.send(APIEndpoint(path: "/api/recommendations", queryItems: [URLQueryItem(name: "limit", value: "\(limit)")]))
    }

    func regenerate() async throws -> RecommendationsResponse {
        try await client.send(APIEndpoint(path: "/api/recommendations/regenerate", method: .post, contentType: nil))
    }
}
