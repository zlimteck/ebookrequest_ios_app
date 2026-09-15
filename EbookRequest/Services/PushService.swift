import Foundation

/// APNs device-token registration — the native equivalent of the web app's Web Push
/// subscribe/unsubscribe (`/api/push/subscribe`, VAPID), but for a raw APNs device token
/// instead of a `PushSubscription` object.
struct PushService {
    let client: APIClient

    private struct RegisterPayload: Encodable { let token: String }
    private struct StatusResponse: Decodable { let enabled: Bool }

    func register(deviceToken: String) async throws {
        let endpoint = try APIEndpoint.json(
            "/api/push/apns/register", method: .post, body: RegisterPayload(token: deviceToken),
            encoder: await client.jsonEncoder
        )
        try await client.send(endpoint)
    }

    func unregister(deviceToken: String) async throws {
        let endpoint = try APIEndpoint.json(
            "/api/push/apns/unregister", method: .post, body: RegisterPayload(token: deviceToken),
            encoder: await client.jsonEncoder
        )
        try await client.send(endpoint)
    }

    /// Whether this server instance has an APNs key configured at all — self-hosted servers
    /// that never set `APNS_KEY_P8` simply won't deliver native push, regardless of what the
    /// user enables client-side. Used to avoid asking for notification permission for nothing.
    func isServerConfigured() async throws -> Bool {
        let response: StatusResponse = try await client.send(APIEndpoint(path: "/api/push/apns-status"))
        return response.enabled
    }
}
