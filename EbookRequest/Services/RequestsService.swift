import Foundation

struct RequestsService {
    let client: APIClient

    private struct MessageResponse: Decodable { let message: String }

    // `/user-edit` is a full edit endpoint server-side: it 400s with "titre et auteur sont
    // obligatoires" unless `title`/`author` are resent alongside every other editable field
    // (format, link, description, thumbnail, pageCount, publishedDate).
    private struct UserEditPayload: Encodable {
        let title: String
        let author: String
        let format: RequestFormat
        let link: String?
        let description: String
        let thumbnail: String
        let pageCount: Int
        let publishedDate: String
        let category: RequestCategory
    }
    private struct UserEditResponse: Decodable { let success: Bool; let request: BookRequest }

    // `/user-comment` takes `comment` (not `userComment`) and only echoes the new comment back,
    // not the full request.
    private struct UserCommentPayload: Encodable { let comment: String }
    private struct UserCommentResponse: Decodable { let success: Bool; let userComment: String }

    // `/comments` only echoes the newly created comment back, not the full request.
    private struct NewCommentPayload: Encodable { let text: String }
    private struct NewCommentResponse: Decodable { let success: Bool; let comment: RequestComment }

    func myRequests(status: RequestStatus? = nil) async throws -> [BookRequest] {
        var queryItems: [URLQueryItem] = []
        if let status {
            queryItems.append(URLQueryItem(name: "status", value: status.rawValue))
        }
        return try await client.send(APIEndpoint(path: "/api/requests/my-requests", queryItems: queryItems))
    }

    /// Instance-wide, anonymized activity feed (issue #40) — every user's completed requests,
    /// not just the caller's own. `category` is only sent when it's a real filter, matching the
    /// server's own validation (`ebook`/`comic`/`manga`, anything else is ignored server-side).
    func activity(page: Int, limit: Int, category: RequestCategory?) async throws -> ActivityFeedResponse {
        var queryItems = [URLQueryItem(name: "page", value: "\(page)"), URLQueryItem(name: "limit", value: "\(limit)")]
        if let category, category != .unspecified {
            queryItems.append(URLQueryItem(name: "category", value: category.rawValue))
        }
        return try await client.send(APIEndpoint(path: "/api/requests/activity", queryItems: queryItems))
    }

    func quota() async throws -> RequestQuota {
        try await client.send(APIEndpoint(path: "/api/requests/quota"))
    }

    /// Admin-only server-side — the users with Calibre-Web enabled an admin can additionally
    /// push a copy to, alongside their configured shelves.
    func calibreShelfTargets() async throws -> [CalibreShelfTargetUser] {
        try await client.send(APIEndpoint(path: "/api/requests/calibre/shelf-targets"))
    }

    /// Admin-only: pushes an already-completed request to other (or the owner's own)
    /// Calibre-Web accounts' shelves — the after-the-fact counterpart to `selectedShelves`/
    /// `extraShelfTargets` set at request-creation time.
    func pushExtraShelves(id: String, targets: [ExtraShelfTarget]) async throws -> [ExtraShelfPushResult] {
        struct Payload: Encodable { let targets: [ExtraShelfTarget] }
        struct Response: Decodable { let results: [ExtraShelfPushResult] }
        // 180 s like the web, same reason as `CalibreService.pushShelves`.
        let endpoint = try APIEndpoint.json(
            "/api/requests/\(id)/extra-shelves", method: .post, body: Payload(targets: targets),
            encoder: await client.jsonEncoder, timeout: 180
        )
        let response: Response = try await client.send(endpoint)
        return response.results
    }

    func checkDuplicate(title: String, author: String) async throws -> DuplicateCheckResponse {
        try await client.send(APIEndpoint(
            path: "/api/requests/check-duplicate",
            queryItems: [URLQueryItem(name: "title", value: title), URLQueryItem(name: "author", value: author)]
        ))
    }

    func checkAvailability(title: String, author: String) async throws -> AvailabilityCheckResponse {
        struct Payload: Encodable { let title: String; let author: String }
        let endpoint = try APIEndpoint.json(
            "/api/availability/check", method: .post, body: Payload(title: title, author: author),
            encoder: await client.jsonEncoder
        )
        return try await client.send(endpoint)
    }

    @discardableResult
    func create(_ payload: NewRequestPayload) async throws -> BookRequest {
        let endpoint = try APIEndpoint.json("/api/requests", method: .post, body: payload, encoder: await client.jsonEncoder)
        return try await client.send(endpoint)
    }

    func delete(id: String) async throws {
        try await client.send(APIEndpoint(path: "/api/requests/\(id)", method: .delete, contentType: nil))
    }

    /// Sends the completed request's file by email — either to the caller's own account email
    /// (`useOwnEmail: true`) or to an arbitrary address. Server-side quota (`emailSendLimit`,
    /// admin-configurable, never applied to admins) surfaces as a plain 429 `APIError` with no
    /// dedicated endpoint to check it ahead of time.
    struct SendByEmailPayload: Encodable {
        var email: String?
        var useOwnEmail: Bool?
    }

    func sendByEmail(id: String, useOwnEmail: Bool) async throws {
        let payload = SendByEmailPayload(email: nil, useOwnEmail: useOwnEmail)
        let endpoint = try APIEndpoint.json("/api/requests/\(id)/send-email", method: .post, body: payload, encoder: await client.jsonEncoder)
        try await client.send(endpoint)
    }

    func sendByEmail(id: String, email: String) async throws {
        let payload = SendByEmailPayload(email: email, useOwnEmail: nil)
        let endpoint = try APIEndpoint.json("/api/requests/\(id)/send-email", method: .post, body: payload, encoder: await client.jsonEncoder)
        try await client.send(endpoint)
    }

    @discardableResult
    func updateRequestDetails(
        id: String,
        title: String,
        author: String,
        format: RequestFormat,
        link: String,
        description: String,
        thumbnail: String,
        pageCount: Int,
        publishedDate: String,
        category: RequestCategory
    ) async throws -> BookRequest {
        let trimmedLink = link.trimmingCharacters(in: .whitespaces)
        let payload = UserEditPayload(
            title: title, author: author, format: format,
            link: trimmedLink.isEmpty ? nil : trimmedLink,
            description: description, thumbnail: thumbnail,
            pageCount: pageCount, publishedDate: publishedDate, category: category
        )
        let endpoint = try APIEndpoint.json("/api/requests/\(id)/user-edit", method: .patch, body: payload, encoder: await client.jsonEncoder)
        let response: UserEditResponse = try await client.send(endpoint)
        return response.request
    }

    /// Returns just the updated comment text — the endpoint doesn't echo the full request back.
    func updateUserComment(id: String, comment: String) async throws -> String {
        let endpoint = try APIEndpoint.json(
            "/api/requests/\(id)/user-comment", method: .patch, body: UserCommentPayload(comment: comment),
            encoder: await client.jsonEncoder
        )
        let response: UserCommentResponse = try await client.send(endpoint)
        return response.userComment
    }

    /// Returns just the newly created comment — the endpoint doesn't echo the full request back.
    func addComment(id: String, text: String) async throws -> RequestComment {
        let endpoint = try APIEndpoint.json(
            "/api/requests/\(id)/comments", method: .post, body: NewCommentPayload(text: text),
            encoder: await client.jsonEncoder
        )
        let response: NewCommentResponse = try await client.send(endpoint)
        return response.comment
    }

    func markCommentsSeen(id: String) async throws {
        try await client.send(APIEndpoint(path: "/api/requests/\(id)/comments/seen", method: .post, contentType: nil))
    }

    // MARK: Metadata recovery (for requests created without Google Books data — Valentine/
    // Fourtoutici direct-download, the Siri shortcut, etc.)

    private struct MetadataCandidatesResponse: Decodable { let candidates: [MetadataCandidate] }
    private struct ApplyMetadataPayload: Encodable { let googleBooksId: String }
    private struct ApplyMetadataResponse: Decodable { let success: Bool; let request: BookRequest }

    /// Cached for the app's lifetime (see `MetadataSearchCache`) — unlike `/api/books/search`,
    /// this endpoint isn't cached server-side at all, and it fires several real Google Books
    /// calls per request (title variants, author name order) every time this screen appears.
    func metadataCandidates(id: String) async throws -> [MetadataCandidate] {
        if let cached = await MetadataSearchCache.requestMetadataCandidates.value(for: id) {
            return cached
        }
        let response: MetadataCandidatesResponse = try await client.send(APIEndpoint(path: "/api/requests/\(id)/metadata-candidates"))
        await MetadataSearchCache.requestMetadataCandidates.store(response.candidates, for: id)
        return response.candidates
    }

    @discardableResult
    func applyMetadataCandidate(id: String, googleBooksId: String) async throws -> BookRequest {
        let endpoint = try APIEndpoint.json(
            "/api/requests/\(id)/metadata-candidates/apply", method: .post, body: ApplyMetadataPayload(googleBooksId: googleBooksId),
            encoder: await client.jsonEncoder
        )
        let response: ApplyMetadataResponse = try await client.send(endpoint)
        return response.request
    }
}
