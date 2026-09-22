import Foundation

/// Admin-only endpoints on the APNs relay (`/admin/*`) — a different host from this instance's
/// own server, authenticated with the relay's own `ADMIN_SECRET`, not this app's usual
/// `Authorization` token. Returns a plain `503` when the relay has no `ADMIN_SECRET` configured
/// at all (admin surface deliberately never opens "by default").
struct APNsRelayAdminService {
    private struct ErrorResponse: Decodable { let error: String? }

    let relayURL: String
    let adminSecret: String

    func pendingRequests() async throws -> [RelayPendingRequest] {
        try await getList("admin/pending", possibleKeys: ["requests", "pending", "results"])
    }

    func activeInstances() async throws -> [RelayActiveInstance] {
        try await getList("admin/instances", possibleKeys: ["instances", "active", "results"])
    }

    func approve(instanceId: String) async throws {
        try await post("admin/approve/\(instanceId)")
    }

    func reject(instanceId: String) async throws {
        try await post("admin/reject/\(instanceId)")
    }

    // MARK: Networking

    private func makeRequest(path: String, method: String) throws -> URLRequest {
        let trimmed = relayURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard var base = URL(string: trimmed), base.host != nil else { throw APNsRelayError.invalidURL }
        base = base.appendingPathComponent(path)
        var request = URLRequest(url: base)
        request.httpMethod = method
        request.setValue("Bearer \(adminSecret)", forHTTPHeaderField: "Authorization")
        return request
    }

    /// The relay's exact response shape (bare array vs. an object wrapping it) isn't pinned down
    /// anywhere handy — tries a plain array first, then a few likely wrapper keys, instead of
    /// hard-failing on one guess (which otherwise surfaces to the user as Foundation's generic
    /// "le format n'est pas correct", useless for telling which shape was actually wrong).
    private func getList<T: Decodable>(_ path: String, possibleKeys: [String]) async throws -> [T] {
        let (data, response) = try await URLSession.shared.data(for: try makeRequest(path: path, method: "GET"))
        try Self.checkStatus(response, data: data)

        if let direct = try? JSONDecoder().decode([T].self, from: data) {
            return direct
        }
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw APNsRelayError.server("Réponse du relais dans un format inattendu.")
        }
        for key in possibleKeys {
            guard let array = object[key] else { continue }
            if let items: [T] = try? JSONDecoder().decode([T].self, from: JSONSerialization.data(withJSONObject: array)) {
                return items
            }
        }
        throw APNsRelayError.server("Réponse du relais dans un format inattendu.")
    }

    private func post(_ path: String) async throws {
        let (data, response) = try await URLSession.shared.data(for: try makeRequest(path: path, method: "POST"))
        try Self.checkStatus(response, data: data)
    }

    private static func checkStatus(_ response: URLResponse, data: Data) throws {
        guard let http = response as? HTTPURLResponse else { throw APNsRelayError.server("Réponse invalide du relais.") }
        guard (200...299).contains(http.statusCode) else {
            if http.statusCode == 503 {
                throw APNsRelayError.server("Ce relais n'a pas de secret admin configuré (ADMIN_SECRET absent côté serveur).")
            }
            if http.statusCode == 401 || http.statusCode == 403 {
                throw APNsRelayError.server("Secret admin incorrect.")
            }
            let message = (try? JSONDecoder().decode(ErrorResponse.self, from: data))?.error
            throw APNsRelayError.server(message ?? "Erreur du relais (code \(http.statusCode)).")
        }
    }
}
