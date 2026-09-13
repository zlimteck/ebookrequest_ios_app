import Foundation

struct ReleasesService {
    let client: APIClient

    func releases() async throws -> [Release] {
        try await client.send(APIEndpoint(path: "/api/admin/releases"))
    }

    /// `force: true` bypasses the server's 24h cache — use only for an explicit user-triggered
    /// refresh (pull-to-refresh), not the screen's initial load, to avoid hammering GitHub.
    func updateCheck(force: Bool = false) async throws -> UpdateCheckResult {
        var endpoint = APIEndpoint(path: "/api/admin/releases/update-check")
        if force {
            endpoint.queryItems = [URLQueryItem(name: "force", value: "true")]
        }
        return try await client.send(endpoint)
    }
}
