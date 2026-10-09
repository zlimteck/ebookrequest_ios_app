import Foundation

struct AdminUsersService {
    let client: APIClient

    private struct CreateUserPayload: Encodable {
        let username: String
        let email: String
        let password: String
        let role: User.Role
    }
    private struct UpdateUserPayload: Encodable {
        let role: User.Role?
        let requestLimit: Int?
        let requestLimitDays: Int?
        let valentineDirectLimit: Int?
        let valentineDirectLimitDays: Int?
        let emailSendLimit: Int?
        let emailSendLimitDays: Int?
    }
    private struct UserEnvelope: Decodable { let success: Bool; let message: String?; let user: AdminUser }
    private struct ToggleActiveResponse: Decodable { let isActive: Bool; let message: String? }
    private struct MessageResponse: Decodable { let message: String }

    func list() async throws -> [AdminUser] {
        try await client.send(APIEndpoint(path: "/api/admin/users"))
    }

    @discardableResult
    func create(username: String, email: String, password: String, role: User.Role) async throws -> AdminUser {
        let payload = CreateUserPayload(username: username, email: email, password: password, role: role)
        let endpoint = try APIEndpoint.json("/api/admin/users", method: .post, body: payload, encoder: await client.jsonEncoder)
        let response: UserEnvelope = try await client.send(endpoint)
        return response.user
    }

    @discardableResult
    func update(
        id: String,
        role: User.Role?,
        requestLimit: Int?,
        requestLimitDays: Int?,
        valentineDirectLimit: Int? = nil,
        valentineDirectLimitDays: Int? = nil,
        emailSendLimit: Int? = nil,
        emailSendLimitDays: Int? = nil
    ) async throws -> AdminUser {
        let payload = UpdateUserPayload(
            role: role, requestLimit: requestLimit, requestLimitDays: requestLimitDays,
            valentineDirectLimit: valentineDirectLimit, valentineDirectLimitDays: valentineDirectLimitDays,
            emailSendLimit: emailSendLimit, emailSendLimitDays: emailSendLimitDays
        )
        let endpoint = try APIEndpoint.json("/api/admin/users/\(id)", method: .put, body: payload, encoder: await client.jsonEncoder)
        let response: UserEnvelope = try await client.send(endpoint)
        return response.user
    }

    func toggleActive(id: String) async throws -> Bool {
        let response: ToggleActiveResponse = try await client.send(
            APIEndpoint(path: "/api/admin/users/\(id)/toggle-active", method: .patch, contentType: nil)
        )
        return response.isActive
    }

    func delete(id: String) async throws {
        try await client.send(APIEndpoint(path: "/api/admin/users/\(id)", method: .delete, contentType: nil))
    }

    func stats(id: String) async throws -> AdminUserStats {
        try await client.send(APIEndpoint(path: "/api/admin/user-stats/\(id)"))
    }
}
