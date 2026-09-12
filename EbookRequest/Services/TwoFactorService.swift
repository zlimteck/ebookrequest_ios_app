import Foundation

struct TwoFactorService {
    let client: APIClient

    private struct VerifySetupPayload: Encodable {
        let code: String
    }

    private struct DisablePayload: Encodable {
        var password: String?
        var code: String?
    }

    func setup() async throws -> TwoFactorSetup {
        try await client.send(APIEndpoint(path: "/api/auth/2fa/setup"))
    }

    func verifySetup(code: String) async throws -> [String] {
        let payload = VerifySetupPayload(code: code)
        let endpoint = try APIEndpoint.json("/api/auth/2fa/verify-setup", method: .post, body: payload, encoder: await client.jsonEncoder)
        let response: TwoFactorVerifySetupResponse = try await client.send(endpoint)
        return response.recoveryCodes
    }

    func disable(password: String? = nil, code: String? = nil) async throws {
        let payload = DisablePayload(password: password, code: code)
        let endpoint = try APIEndpoint.json("/api/auth/2fa/disable", method: .post, body: payload, encoder: await client.jsonEncoder)
        try await client.send(endpoint)
    }
}
