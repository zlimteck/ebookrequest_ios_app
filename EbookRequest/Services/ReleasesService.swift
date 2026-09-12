import Foundation

struct ReleasesService {
    let client: APIClient

    func releases() async throws -> [Release] {
        try await client.send(APIEndpoint(path: "/api/admin/releases"))
    }

    func updateCheck() async throws -> UpdateCheckResult {
        try await client.send(APIEndpoint(path: "/api/admin/releases/update-check"))
    }
}
