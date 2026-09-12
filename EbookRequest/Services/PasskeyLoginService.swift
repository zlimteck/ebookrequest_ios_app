import Foundation

/// `authenticate-options`/`authenticate-verify` are the only passkey routes that must work
/// *before* the app has an access token (that's the whole point — logging in). The shared
/// `APIClient` actor requires a configured baseURL *and* token for every request, so this
/// bypasses it entirely with a plain `URLSession` call rather than loosening that invariant
/// for every other caller.
struct PasskeyLoginService {
    let baseURL: URL

    struct AuthenticationOptions: Decodable {
        let challenge: String
        let challengeId: String
    }

    struct AuthenticateResult: Decodable {
        let role: String
        let token: String?
    }

    func authenticateOptions() async throws -> AuthenticationOptions {
        var request = URLRequest(url: baseURL.appendingPathComponent("/api/auth/passkey/authenticate-options"))
        request.httpMethod = "POST"
        request.setValue(appUserAgent, forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession.shared.data(for: request)
        try Self.validate(response, data: data)
        return try JSONDecoder().decode(AuthenticationOptions.self, from: data)
    }

    func authenticateVerify(response: WebAuthnAssertionResponse, challengeId: String) async throws -> AuthenticateResult {
        struct Payload: Encodable {
            let response: WebAuthnAssertionResponse
            let challengeId: String
        }
        var request = URLRequest(url: baseURL.appendingPathComponent("/api/auth/passkey/authenticate-verify"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(appUserAgent, forHTTPHeaderField: "User-Agent")
        request.httpBody = try JSONEncoder().encode(Payload(response: response, challengeId: challengeId))
        let (data, urlResponse) = try await URLSession.shared.data(for: request)
        try Self.validate(urlResponse, data: data)
        return try JSONDecoder().decode(AuthenticateResult.self, from: data)
    }

    private static func validate(_ response: URLResponse, data: Data) throws {
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            struct ServerError: Decodable { let error: String? }
            let message = (try? JSONDecoder().decode(ServerError.self, from: data))?.error
            throw PasskeyLoginError.server(message ?? "Erreur serveur.")
        }
    }
}

enum PasskeyLoginError: LocalizedError {
    case server(String)

    var errorDescription: String? {
        switch self {
        case .server(let message): return message
        }
    }
}
