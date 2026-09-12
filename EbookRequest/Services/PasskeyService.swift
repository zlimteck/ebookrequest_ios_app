import Foundation

/// Registration (`registerOptions`/`registerVerify`) only actually works in the "Full" build
/// (needs the Associated Domains entitlement — see `PasskeyAuthService`); the lite build can
/// still call these methods, they'll just fail at the OS level with no entitlement to back
/// them. Login (`authenticate-options`/`authenticate-verify`) is handled separately by
/// `PasskeyLoginService`, since it must work before the app has an access token at all.
struct PasskeyService {
    let client: APIClient

    private struct RenamePayload: Encodable { let name: String }

    struct RegistrationOptions: Decodable {
        struct UserInfo: Decodable { let id: String; let name: String }
        let challenge: String
        let user: UserInfo
    }

    private struct RegisterVerifyPayload: Encodable {
        let response: WebAuthnAttestationResponse
        let name: String
    }

    func list() async throws -> [Passkey] {
        try await client.send(APIEndpoint(path: "/api/auth/passkey/list"))
    }

    func registerOptions() async throws -> RegistrationOptions {
        try await client.send(APIEndpoint(path: "/api/auth/passkey/register-options", method: .post, body: nil, contentType: nil))
    }

    func registerVerify(response: WebAuthnAttestationResponse, name: String) async throws {
        let endpoint = try APIEndpoint.json(
            "/api/auth/passkey/register-verify", method: .post, body: RegisterVerifyPayload(response: response, name: name),
            encoder: await client.jsonEncoder
        )
        try await client.send(endpoint)
    }

    func rename(credentialID: String, name: String) async throws {
        let endpoint = try APIEndpoint.json(
            "/api/auth/passkey/\(credentialID)/rename", method: .patch, body: RenamePayload(name: name),
            encoder: await client.jsonEncoder
        )
        try await client.send(endpoint)
    }

    func delete(credentialID: String) async throws {
        try await client.send(APIEndpoint(path: "/api/auth/passkey/\(credentialID)", method: .delete, contentType: nil))
    }
}
