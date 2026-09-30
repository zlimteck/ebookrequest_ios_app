import Foundation

enum APNsRelayError: LocalizedError {
    case invalidURL
    case server(String)

    var errorDescription: String? {
        switch self {
        case .invalidURL: return "URL du relais invalide."
        case .server(let message): return message
        }
    }
}

/// Talks directly to the APNs push relay (a separate host from this instance's own server, e.g.
/// `push-relay.ebookrequest.fr`) — self-service registration only, never the per-instance
/// `/send` endpoint (that's server-to-server, not something the app calls).
enum APNsRelayStatus: String {
    case pending
    case active
}

struct APNsRelayService {
    private struct RegisterResponse: Decodable { let token: String }
    private struct StatusResponse: Decodable { let status: String }
    private struct ErrorResponse: Decodable { let error: String? }

    /// Returns the plaintext token the relay just issued — usable only once its operator
    /// approves the request (`POST /register-request` marks it "pending", not active).
    func registerRequest(relayURL: String, instanceId: String, label: String, domain: String) async throws -> String {
        let trimmed = relayURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard var base = URL(string: trimmed), base.host != nil else { throw APNsRelayError.invalidURL }
        base = base.appendingPathComponent("register-request")

        var request = URLRequest(url: base)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(["instanceId": instanceId, "label": label, "domain": domain])

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw APNsRelayError.server("Réponse invalide du relais.") }
        guard (200...299).contains(http.statusCode) else {
            let message = (try? JSONDecoder().decode(ErrorResponse.self, from: data))?.error
            throw APNsRelayError.server(message ?? "Erreur du relais (code \(http.statusCode)).")
        }
        return try JSONDecoder().decode(RegisterResponse.self, from: data).token
    }

    /// Lets the requester itself check whether its demand has been approved, authenticated by its
    /// own instance token (never the relay's `ADMIN_SECRET`, which the requester doesn't have).
    func status(relayURL: String, token: String) async throws -> APNsRelayStatus {
        let trimmed = relayURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard var base = URL(string: trimmed), base.host != nil else { throw APNsRelayError.invalidURL }
        base = base.appendingPathComponent("status")

        var request = URLRequest(url: base)
        request.httpMethod = "GET"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw APNsRelayError.server("Réponse invalide du relais.") }
        if http.statusCode == 404 {
            throw APNsRelayError.server("Token inconnu du relais.")
        }
        guard (200...299).contains(http.statusCode) else {
            let message = (try? JSONDecoder().decode(ErrorResponse.self, from: data))?.error
            throw APNsRelayError.server(message ?? "Erreur du relais (code \(http.statusCode)).")
        }
        let raw = try JSONDecoder().decode(StatusResponse.self, from: data).status
        guard let status = APNsRelayStatus(rawValue: raw) else {
            throw APNsRelayError.server("Statut du relais inconnu (\(raw)).")
        }
        return status
    }

    /// Self-service — removes this instance's own entry from the relay (`pending` or `active`),
    /// authenticated the same way as `status`. Irreversible: a new token would need a fresh
    /// `registerRequest` + operator approval, there's no way to get the same token back.
    func revoke(relayURL: String, token: String) async throws {
        let trimmed = relayURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard var base = URL(string: trimmed), base.host != nil else { throw APNsRelayError.invalidURL }
        base = base.appendingPathComponent("revoke")

        var request = URLRequest(url: base)
        request.httpMethod = "POST"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw APNsRelayError.server("Réponse invalide du relais.") }
        if http.statusCode == 401 {
            throw APNsRelayError.server("Token inconnu du relais.")
        }
        guard (200...299).contains(http.statusCode) else {
            let message = (try? JSONDecoder().decode(ErrorResponse.self, from: data))?.error
            throw APNsRelayError.server(message ?? "Erreur du relais (code \(http.statusCode)).")
        }
    }
}
