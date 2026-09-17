import Foundation

struct AdminService {
    let client: APIClient

    private struct StatsResponse: Decodable { let success: Bool; let data: AdminStats }
    private struct HealthResponse: Decodable { let success: Bool; let services: ServicesHealth }
    private struct StatusPayload: Encodable { let status: RequestStatus; let reason: String? }
    private struct CommentPayload: Encodable { let comment: String }
    private struct DownloadLinkPayload: Encodable { let downloadLink: String }
    private struct ExistingFilePayload: Encodable { let existingFilePath: String }
    private struct ClearSearchCacheResponse: Decodable { let success: Bool; let cleared: Int }
    private struct UploadsListResponse: Decodable { let success: Bool; let files: [AdminUploadedFile] }

    func stats() async throws -> AdminStats {
        let response: StatsResponse = try await client.send(APIEndpoint(path: "/api/admin/stats"))
        return response.data
    }

    func health() async throws -> ServicesHealth {
        let response: HealthResponse = try await client.send(APIEndpoint(path: "/api/admin/health"))
        return response.services
    }

    func allRequests(status: RequestStatus? = nil) async throws -> [BookRequest] {
        var queryItems: [URLQueryItem] = []
        if let status {
            queryItems.append(URLQueryItem(name: "status", value: status.rawValue))
        }
        return try await client.send(APIEndpoint(path: "/api/requests/all", queryItems: queryItems))
    }

    @discardableResult
    func updateStatus(id: String, status: RequestStatus, reason: String? = nil) async throws -> BookRequest {
        let endpoint = try APIEndpoint.json(
            "/api/requests/\(id)/status", method: .patch, body: StatusPayload(status: status, reason: reason),
            encoder: await client.jsonEncoder
        )
        return try await client.send(endpoint)
    }

    @discardableResult
    func updateAdminComment(id: String, comment: String) async throws -> BookRequest {
        let endpoint = try APIEndpoint.json(
            "/api/requests/\(id)/comment", method: .patch, body: CommentPayload(comment: comment),
            encoder: await client.jsonEncoder
        )
        return try await client.send(endpoint)
    }

    @discardableResult
    func setDownloadLink(id: String, link: String) async throws -> BookRequest {
        let endpoint = try APIEndpoint.json(
            "/api/requests/\(id)/download-link", method: .patch, body: DownloadLinkPayload(downloadLink: link),
            encoder: await client.jsonEncoder
        )
        return try await client.send(endpoint)
    }

    /// Files already sitting in the server's `uploads/books` folder — reusable for a request
    /// instead of re-uploading (e.g. it was uploaded for a different, now-deleted request).
    func uploadsList() async throws -> [AdminUploadedFile] {
        let response: UploadsListResponse = try await client.send(APIEndpoint(path: "/api/admin/uploads-list"))
        return response.files
    }

    @discardableResult
    func selectExistingFile(id: String, filePath: String) async throws -> BookRequest {
        let endpoint = try APIEndpoint.json(
            "/api/requests/\(id)/download-link", method: .patch, body: ExistingFilePayload(existingFilePath: filePath),
            encoder: await client.jsonEncoder
        )
        return try await client.send(endpoint)
    }

    @discardableResult
    func uploadDownloadFile(id: String, filename: String, mimeType: String, fileData: Data) async throws -> BookRequest {
        var form = MultipartFormData()
        form.addFile(fieldName: "file", filename: filename, mimeType: mimeType, fileData: fileData)
        let endpoint = APIEndpoint(
            path: "/api/requests/\(id)/download-link", method: .patch,
            body: form.finalize(), contentType: form.contentType
        )
        return try await client.send(endpoint)
    }

    /// Clears the server's in-memory search cache (Google Books/Hardcover/Open Library,
    /// 5 min TTL) — useful right after a connector config change to see fresh results
    /// without waiting out the TTL. Returns the number of entries cleared.
    @discardableResult
    func clearSearchCache() async throws -> Int {
        let endpoint = APIEndpoint(path: "/api/admin/search-cache/clear", method: .post, body: nil, contentType: nil)
        let response: ClearSearchCacheResponse = try await client.send(endpoint)
        return response.cleared
    }
}
