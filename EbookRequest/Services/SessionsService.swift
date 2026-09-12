import Foundation

struct SessionsService {
    let client: APIClient

    private struct RevokeAllResponse: Decodable { let success: Bool; let revoked: Int }

    func list() async throws -> [UserSession] {
        try await client.send(APIEndpoint(path: "/api/sessions"))
    }

    func revoke(id: String) async throws {
        try await client.send(APIEndpoint(path: "/api/sessions/\(id)", method: .delete, contentType: nil))
    }

    /// Revokes every session except the current one; returns how many were revoked.
    @discardableResult
    func revokeAll() async throws -> Int {
        let response: RevokeAllResponse = try await client.send(APIEndpoint(path: "/api/sessions", method: .delete, contentType: nil))
        return response.revoked
    }
}
