import Foundation

struct AppInfoService {
    let client: APIClient

    private struct HealthResponse: Decodable {
        let status: String
        let version: String
    }

    /// The EbookRequest server's own version — public endpoint, no auth required.
    func serverVersion() async throws -> String {
        let response: HealthResponse = try await client.send(APIEndpoint(path: "/api/health"))
        return response.version
    }
}
