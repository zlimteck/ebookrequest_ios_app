import Foundation

struct HardcoverService {
    let client: APIClient

    private struct UpdatePayload: Encodable {
        let enabled: Bool
        var apiKey: String?
        var _hasApiKey: Bool?
    }
    private struct TestPayload: Encodable { var apiKey: String? }

    func config() async throws -> HardcoverConfig {
        try await client.send(APIEndpoint(path: "/api/users/hardcover"))
    }

    /// `apiKey` is only sent (and so only ever touched server-side) when non-`nil` — passing
    /// `nil` here keeps whatever key is already saved, matching the server's own guard against
    /// accidentally wiping it on a bare enable/disable toggle (see `PUT /api/users/hardcover`).
    @discardableResult
    func update(enabled: Bool, apiKey: String?, hasApiKey: Bool) async throws -> HardcoverConfig {
        let payload = UpdatePayload(enabled: enabled, apiKey: apiKey, _hasApiKey: apiKey == nil ? hasApiKey : nil)
        let endpoint = try APIEndpoint.json("/api/users/hardcover", method: .put, body: payload, encoder: await client.jsonEncoder)
        return try await client.send(endpoint)
    }

    /// `apiKey: nil` re-tests the already-saved key server-side.
    func test(apiKey: String?) async throws -> HardcoverTestResult {
        let endpoint = try APIEndpoint.json("/api/users/hardcover/test", method: .post, body: TestPayload(apiKey: apiKey), encoder: await client.jsonEncoder)
        return try await client.send(endpoint)
    }

    func syncNow() async throws -> HardcoverSyncNowResult {
        try await client.send(APIEndpoint(path: "/api/users/hardcover/sync-now", method: .post, contentType: nil))
    }

    func importLibrary() async throws -> HardcoverImportResult {
        try await client.send(APIEndpoint(path: "/api/users/hardcover/import", method: .post, contentType: nil))
    }
}
