import Foundation

struct CalibreService {
    let client: APIClient

    private struct UpdatePayload: Encodable {
        var enabled: Bool?
        var url: String?
        var username: String?
        var password: String?
        var shelves: [CalibreShelf]?
        var apiFlavor: String?
    }

    private struct TestPayload: Encodable {
        var url: String?
        var username: String?
        var password: String?
    }

    private struct SuccessResponse: Decodable {
        let success: Bool
    }

    func config() async throws -> CalibreConfig {
        try await client.send(APIEndpoint(path: "/api/users/calibre"))
    }

    @discardableResult
    func update(
        enabled: Bool? = nil,
        url: String? = nil,
        username: String? = nil,
        password: String? = nil,
        shelves: [CalibreShelf]? = nil,
        apiFlavor: String? = nil
    ) async throws -> Bool {
        let payload = UpdatePayload(enabled: enabled, url: url, username: username, password: password, shelves: shelves, apiFlavor: apiFlavor)
        let endpoint = try APIEndpoint.json("/api/users/calibre", method: .put, body: payload, encoder: await client.jsonEncoder)
        let response: SuccessResponse = try await client.send(endpoint)
        return response.success
    }

    func test(url: String? = nil, username: String? = nil, password: String? = nil) async throws -> CalibreTestResult {
        let payload = TestPayload(url: url, username: username, password: password)
        let endpoint = try APIEndpoint.json("/api/users/calibre/test", method: .post, body: payload, encoder: await client.jsonEncoder)
        return try await client.send(endpoint)
    }

    func discoverShelves() async throws -> CalibreShelvesResponse {
        try await client.send(APIEndpoint(path: "/api/users/calibre/shelves"))
    }

    func sync() async throws -> CalibreSyncResult {
        try await client.send(APIEndpoint(path: "/api/users/calibre/sync", method: .post, body: nil, contentType: nil))
    }
}
