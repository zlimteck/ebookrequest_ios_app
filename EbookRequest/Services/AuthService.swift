import Foundation

struct AuthService {
    let client: APIClient

    private struct CheckTokenResponse: Decodable {
        let user: User
    }

    /// Validates the stored credentials against `GET /api/auth/check-token`.
    func checkToken() async throws -> User {
        let response: CheckTokenResponse = try await client.send(APIEndpoint(path: "/api/auth/check-token"))
        return response.user
    }
}
