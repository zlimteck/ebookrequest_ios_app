import Foundation

struct InvitationsService {
    let client: APIClient

    private struct InvitationsResponse: Decodable { let success: Bool; let invitations: [Invitation] }
    private struct InvitationResponse: Decodable { let success: Bool; let invitation: Invitation }
    private struct CodesResponse: Decodable { let success: Bool; let codes: [InvitationCode] }
    private struct CodeResponse: Decodable { let success: Bool; let invitationCode: InvitationCode }
    private struct ToggleResponse: Decodable { let success: Bool; let isActive: Bool }

    // MARK: Email invitations

    func list() async throws -> [Invitation] {
        let response: InvitationsResponse = try await client.send(APIEndpoint(path: "/api/invitations"))
        return response.invitations
    }

    @discardableResult
    func invite(email: String) async throws -> Invitation {
        struct Payload: Encodable { let email: String }
        let endpoint = try APIEndpoint.json("/api/invitations", method: .post, body: Payload(email: email), encoder: await client.jsonEncoder)
        let response: InvitationResponse = try await client.send(endpoint)
        return response.invitation
    }

    func resend(id: String) async throws {
        try await client.send(APIEndpoint(path: "/api/invitations/\(id)/resend", method: .post, contentType: nil))
    }

    func cancel(id: String) async throws {
        try await client.send(APIEndpoint(path: "/api/invitations/\(id)", method: .delete, contentType: nil))
    }

    // MARK: Invitation codes

    func listCodes() async throws -> [InvitationCode] {
        let response: CodesResponse = try await client.send(APIEndpoint(path: "/api/invitation-codes"))
        return response.codes
    }

    @discardableResult
    func createCode(maxUses: Int, expiresInDays: Int?) async throws -> InvitationCode {
        struct Payload: Encodable { let maxUses: Int; let expiresAt: Date? }
        let expiresAt = expiresInDays.map { Date().addingTimeInterval(TimeInterval($0) * 86400) }
        let endpoint = try APIEndpoint.json(
            "/api/invitation-codes", method: .post, body: Payload(maxUses: maxUses, expiresAt: expiresAt),
            encoder: await client.jsonEncoder
        )
        let response: CodeResponse = try await client.send(endpoint)
        return response.invitationCode
    }

    func toggleCode(id: String) async throws -> Bool {
        let response: ToggleResponse = try await client.send(
            APIEndpoint(path: "/api/invitation-codes/\(id)/toggle", method: .patch, contentType: nil)
        )
        return response.isActive
    }

    func deleteCode(id: String) async throws {
        try await client.send(APIEndpoint(path: "/api/invitation-codes/\(id)", method: .delete, contentType: nil))
    }
}
