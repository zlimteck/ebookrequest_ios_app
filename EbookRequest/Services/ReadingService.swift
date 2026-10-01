import Foundation

struct ReadingService {
    let client: APIClient

    private struct AddPayload: Encodable {
        let title: String
        let author: String
        let thumbnail: String?
        let googleBooksId: String?
    }

    private struct UpdatePayload: Encodable {
        var status: ReadingStatus?
        var rating: Int?
        var epubLocation: String?
        var readingProgress: Int?
        var notes: String?
        var thumbnail: String?
    }

    private struct MessageResponse: Decodable { let message: String }

    func list(status: ReadingStatus? = nil) async throws -> [ReadingEntry] {
        var queryItems: [URLQueryItem] = []
        if let status {
            queryItems.append(URLQueryItem(name: "status", value: status.rawValue))
        }
        return try await client.send(APIEndpoint(path: "/api/reading", queryItems: queryItems))
    }

    @discardableResult
    func add(title: String, author: String, thumbnail: String?, googleBooksId: String?) async throws -> ReadingEntry {
        let payload = AddPayload(title: title, author: author, thumbnail: thumbnail, googleBooksId: googleBooksId)
        let endpoint = try APIEndpoint.json("/api/reading", method: .post, body: payload, encoder: await client.jsonEncoder)
        return try await client.send(endpoint)
    }

    @discardableResult
    func update(
        id: String,
        status: ReadingStatus? = nil,
        rating: Int? = nil,
        epubLocation: String? = nil,
        readingProgress: Int? = nil,
        notes: String? = nil,
        thumbnail: String? = nil
    ) async throws -> ReadingEntry {
        let payload = UpdatePayload(status: status, rating: rating, epubLocation: epubLocation, readingProgress: readingProgress, notes: notes, thumbnail: thumbnail)
        let endpoint = try APIEndpoint.json("/api/reading/\(id)", method: .put, body: payload, encoder: await client.jsonEncoder)
        return try await client.send(endpoint)
    }

    func delete(id: String) async throws {
        try await client.send(APIEndpoint(path: "/api/reading/\(id)", method: .delete, contentType: nil))
    }
}
