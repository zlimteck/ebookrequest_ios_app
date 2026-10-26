import Foundation

struct AdminService {
    let client: APIClient
    /// Base wait before re-sending a chunk that failed transiently (attempt n waits n x this).
    /// Injectable only so tests don't sit through real seconds.
    var chunkRetryDelay: TimeInterval = 2

    private struct StatsResponse: Decodable { let success: Bool; let data: AdminStats }
    private struct HealthResponse: Decodable { let success: Bool; let services: ServicesHealth }
    private struct StatusPayload: Encodable { let status: RequestStatus; let reason: String? }
    private struct CommentPayload: Encodable { let comment: String }
    private struct DownloadLinkPayload: Encodable { let downloadLink: String }
    private struct ExistingFilePayload: Encodable { let existingFilePath: String }
    private struct ClearSearchCacheResponse: Decodable { let success: Bool; let cleared: Int }
    private struct UploadsListResponse: Decodable { let success: Bool; let files: [AdminUploadedFile] }
    private struct ManagedFilesResponse: Decodable { let success: Bool; let files: [AdminManagedFile] }
    private struct RenamePayload: Encodable { let name: String; let newName: String }
    private struct RenameResponse: Decodable { let success: Bool; let filePath: String; let updatedRequests: Int }
    private struct DeletePayload: Encodable { let name: String; let confirm: Bool }
    private struct UploadFilePayload: Decodable { let name: String; let filePath: String }
    private struct UploadFileResponse: Decodable { let success: Bool; let file: UploadFilePayload }
    private struct DeleteFileResponse: Decodable {
        let success: Bool
        let requiresConfirmation: Bool?
        let linkedRequests: [LinkedRequestSummary]?
        let unlinkedRequests: Int?
    }
    private struct ChunkInitPayload: Encodable { let filename: String }
    private struct ChunkInitResponse: Decodable { let uploadId: String }
    private struct ChunkFinalizePayload: Encodable { let uploadId: String; let totalChunks: Int; let filename: String }
    /// `filename` is deliberately NOT decoded here — the server stopped sending it back (as of
    /// `src/routes/chunkedUpload.js` commit `5d7b32c`, 2026-10-26); only `filePath` remains, and
    /// `ChunkedUploadResult.filename` is now derived from it (`"books/<filename>"`) instead.
    /// `promoted: false` means the file is reassembled locally and already usable, but the S3/
    /// WebDAV copy is still running in the background — poll `/finalize/status/:uploadId` until
    /// it reports `done: true` before treating the upload as fully settled.
    private struct ChunkFinalizeResponse: Decodable { let success: Bool; let filePath: String; let promoted: Bool }
    private struct ChunkFinalizeStatusResponse: Decodable { let done: Bool; let error: String? }
    private struct ChunkAbortPayload: Encodable { let uploadId: String }
    private struct ChunkAckResponse: Decodable { let success: Bool }

    /// Same numbers as the web (`frontend/src/utils/chunkedUpload.js`): chunk only past 80 MB, to
    /// stay under a 100 MB per-request payload cap a proxy in front of the instance may enforce
    /// (Cloudflare's free plan, not configurable) — 20 MB chunks, well under the server's own 25 MB
    /// per-chunk limit.
    static let chunkThreshold = 80 * 1024 * 1024
    private static let chunkSize = 20 * 1024 * 1024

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

    // MARK: File manager (GET /api/admin/files) — the fuller listing behind the "Gestionnaire de
    // fichiers" admin screen, with per-file `linkedRequests` so a delete's confirmation dialog
    // never needs a second round-trip.

    func managedFiles() async throws -> [AdminManagedFile] {
        let response: ManagedFilesResponse = try await client.send(APIEndpoint(path: "/api/admin/files"))
        return response.files
    }

    /// `newName`'s extension is optional server-side (re-added automatically if missing) — passed
    /// through exactly as typed.
    @discardableResult
    func renameFile(name: String, newName: String) async throws -> (filePath: String, updatedRequests: Int) {
        let endpoint = try APIEndpoint.json(
            "/api/admin/files/rename", method: .patch, body: RenamePayload(name: name, newName: newName),
            encoder: await client.jsonEncoder
        )
        let response: RenameResponse = try await client.send(endpoint)
        return (response.filePath, response.updatedRequests)
    }

    /// First call without `confirm` (or with `confirm: false`) when the file's `linkedRequests`
    /// is empty or unknown — the server itself refuses (`requiresConfirmation: true`, with the
    /// exact linked requests) if it turns out to be in use, so this is safe to call speculatively.
    func deleteFile(name: String, confirm: Bool) async throws -> FileDeleteOutcome {
        let endpoint = try APIEndpoint.json(
            "/api/admin/files", method: .delete, body: DeletePayload(name: name, confirm: confirm),
            encoder: await client.jsonEncoder
        )
        let response: DeleteFileResponse = try await client.send(endpoint)
        if response.requiresConfirmation == true {
            return .requiresConfirmation(response.linkedRequests ?? [])
        }
        return .deleted(unlinkedRequests: response.unlinkedRequests ?? 0)
    }

    /// Uploads a large file in pieces (`/api/admin/chunked-upload/*`) and returns the server-side
    /// `filePath` (`books/<name>`) of the reassembled file, already sitting in `uploads/books` —
    /// usable straight away as an "existing file" (see `selectExistingFile`), or just listed by the
    /// file manager. Best-effort `abort` on any failure so the server doesn't keep orphan chunks
    /// (it also sweeps stale ones after 24 h on its own).
    func uploadChunked(
        filename: String, mimeType: String, fileData: Data,
        onProgress: (@Sendable (Double) -> Void)? = nil
    ) async throws -> ChunkedUploadResult {
        let initEndpoint = try APIEndpoint.json(
            "/api/admin/chunked-upload/init", method: .post, body: ChunkInitPayload(filename: filename),
            encoder: await client.jsonEncoder
        )
        let initResponse: ChunkInitResponse = try await client.send(initEndpoint)
        let uploadId = initResponse.uploadId
        let totalChunks = (fileData.count + Self.chunkSize - 1) / Self.chunkSize

        do {
            for index in 0..<totalChunks {
                try Task.checkCancellation()
                let start = fileData.startIndex + index * Self.chunkSize
                let end = min(start + Self.chunkSize, fileData.endIndex)
                var form = MultipartFormData()
                form.addField(name: "uploadId", value: uploadId)
                form.addField(name: "index", value: String(index))
                form.addFile(fieldName: "chunk", filename: filename, mimeType: mimeType, fileData: fileData.subdata(in: start..<end))
                let chunkEndpoint = APIEndpoint(
                    path: "/api/admin/chunked-upload/chunk", method: .post,
                    body: form.finalize(), contentType: form.contentType
                )
                try await sendChunk(chunkEndpoint)
                onProgress?(Double(index + 1) / Double(totalChunks))
            }

            let finalizeEndpoint = try APIEndpoint.json(
                "/api/admin/chunked-upload/finalize", method: .post,
                body: ChunkFinalizePayload(uploadId: uploadId, totalChunks: totalChunks, filename: filename),
                encoder: await client.jsonEncoder
            )
            let finalizeResponse: ChunkFinalizeResponse = try await client.send(finalizeEndpoint)
            if !finalizeResponse.promoted {
                try await awaitPromotion(uploadId: uploadId)
            }
            let derivedFilename = finalizeResponse.filePath.split(separator: "/").last.map(String.init) ?? finalizeResponse.filePath
            return ChunkedUploadResult(filename: derivedFilename, filePath: finalizeResponse.filePath)
        } catch {
            if let abortEndpoint = try? APIEndpoint.json(
                "/api/admin/chunked-upload/abort", method: .post, body: ChunkAbortPayload(uploadId: uploadId),
                encoder: await client.jsonEncoder
            ) {
                let _: ChunkAckResponse? = try? await client.send(abortEndpoint)
            }
            throw error
        }
    }

    /// A phone upload over cellular/Wi-Fi hand-offs loses a request now and then — one dropped
    /// 20 MB chunk shouldn't throw away every chunk already sent. Re-sending is safe: the server
    /// writes a chunk to a file named after its index, so a repeat just overwrites it. Only
    /// transient failures are retried (network, 5xx, 408, 429); a 4xx (bad extension, unknown
    /// upload id...) won't get better by waiting and fails immediately.
    private func sendChunk(_ endpoint: APIEndpoint, maxAttempts: Int = 3) async throws {
        var attempt = 1
        while true {
            do {
                let _: ChunkAckResponse = try await client.send(endpoint)
                return
            } catch let error as APIError where attempt < maxAttempts && Self.isTransient(error) {
                try await Task.sleep(for: .seconds(chunkRetryDelay * Double(attempt)))
                attempt += 1
            }
        }
    }

    /// Polls `GET /api/admin/chunked-upload/finalize/status/:uploadId` until the background
    /// promotion to S3/WebDAV finishes — the reassembled file is already usable locally while
    /// this runs (`/finalize` already returned successfully), this only delays how long
    /// `uploadChunked` itself takes to return, matching the "wait for the real end state" shape
    /// callers already expect from it. 2s interval, same as `BookStorageViewModel`'s own
    /// migration-status polling.
    private func awaitPromotion(uploadId: String) async throws {
        while true {
            let status: ChunkFinalizeStatusResponse = try await client.send(
                APIEndpoint(path: "/api/admin/chunked-upload/finalize/status/\(uploadId)")
            )
            if let error = status.error {
                throw APIError.server(status: 500, message: error)
            }
            if status.done { return }
            try await Task.sleep(for: .seconds(2))
        }
    }

    private static func isTransient(_ error: APIError) -> Bool {
        switch error {
        case .network: true
        case .server(let status, _): status >= 500 || status == 408 || status == 429
        default: false
        }
    }

    struct ChunkedUploadResult: Sendable {
        let filename: String
        let filePath: String
    }

    /// Generic upload straight into `uploads/books` — unlike `uploadDownloadFile`, not tied to
    /// any request. Past `chunkThreshold` it goes through `uploadChunked` instead of one request.
    @discardableResult
    func uploadManagedFile(
        filename: String, mimeType: String, fileData: Data,
        onProgress: (@Sendable (Double) -> Void)? = nil
    ) async throws -> AdminManagedFile {
        if fileData.count > Self.chunkThreshold {
            let result = try await uploadChunked(filename: filename, mimeType: mimeType, fileData: fileData, onProgress: onProgress)
            return AdminManagedFile(name: result.filename, filePath: result.filePath, size: fileData.count, modifiedAt: Date(), linkedRequests: [])
        }
        var form = MultipartFormData()
        form.addFile(fieldName: "file", filename: filename, mimeType: mimeType, fileData: fileData)
        let endpoint = APIEndpoint(
            path: "/api/admin/files", method: .post,
            body: form.finalize(), contentType: form.contentType
        )
        let response: UploadFileResponse = try await client.send(endpoint)
        return AdminManagedFile(name: response.file.name, filePath: response.file.filePath, size: 0, modifiedAt: Date(), linkedRequests: [])
    }

    @discardableResult
    func selectExistingFile(id: String, filePath: String) async throws -> BookRequest {
        let endpoint = try APIEndpoint.json(
            "/api/requests/\(id)/download-link", method: .patch, body: ExistingFilePayload(existingFilePath: filePath),
            encoder: await client.jsonEncoder
        )
        return try await client.send(endpoint)
    }

    /// Past `chunkThreshold` the file goes up through `uploadChunked` first, then is attached to
    /// the request as an "existing file" — same two-step flow as the web's `handleSaveDownloadLink`.
    @discardableResult
    func uploadDownloadFile(
        id: String, filename: String, mimeType: String, fileData: Data,
        onProgress: (@Sendable (Double) -> Void)? = nil
    ) async throws -> BookRequest {
        if fileData.count > Self.chunkThreshold {
            let result = try await uploadChunked(filename: filename, mimeType: mimeType, fileData: fileData, onProgress: onProgress)
            return try await selectExistingFile(id: id, filePath: result.filePath)
        }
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

    // MARK: Suivi d'auteurs (issue #48) — admin-only toggle + per-user follow limit.

    func authorFollowConfig() async throws -> AuthorFollowAdminConfig {
        try await client.send(APIEndpoint(path: "/api/admin/author-follow/config"))
    }

    func updateAuthorFollow(_ config: AuthorFollowAdminConfig) async throws {
        let endpoint = try APIEndpoint.json("/api/admin/author-follow/config", method: .put, body: config, encoder: await client.jsonEncoder)
        try await client.send(endpoint)
    }

    // MARK: Prochaines sorties (issue #52) — admin-only toggle + Hardcover language filter.

    func upcomingReleasesAdminConfig() async throws -> UpcomingReleasesAdminConfig {
        try await client.send(APIEndpoint(path: "/api/admin/upcoming-releases/config"))
    }

    func updateUpcomingReleases(_ config: UpcomingReleasesAdminConfig) async throws {
        let endpoint = try APIEndpoint.json("/api/admin/upcoming-releases/config", method: .put, body: config, encoder: await client.jsonEncoder)
        try await client.send(endpoint)
    }
}
