import AppIntents
import Foundation

/// `AppEntity` wrapping a `BookRequest` — same reasoning as `BookEntity` (real autocompletion +
/// Spotlight/Siri indexing via `IndexedEntity`), for Demandes instead of Bibliothèque.
struct RequestEntity: AppEntity, IndexedEntity {
    let id: String
    let title: String
    let author: String
    let status: RequestStatus

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Demande"
    static let defaultQuery = RequestEntityQuery()

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(title)", subtitle: "\(author) — \(status.displayName)")
    }

    init(request: BookRequest) {
        id = request.id
        title = request.title
        author = request.author
        status = request.status
    }
}

struct RequestEntityQuery: EntityQuery, EntityStringQuery {
    func entities(for identifiers: [RequestEntity.ID]) async throws -> [RequestEntity] {
        let requests = try await Self.requests()
        return requests.filter { identifiers.contains($0.id) }.map(RequestEntity.init)
    }

    func entities(matching string: String) async throws -> [RequestEntity] {
        let requests = try await Self.requests()
        return requests
            .filter { $0.title.localizedCaseInsensitiveContains(string) || $0.author.localizedCaseInsensitiveContains(string) }
            .map(RequestEntity.init)
    }

    /// Completed, downloadable requests are the most actionable ones to suggest — "about to
    /// read" matches `ReadyToReadCountIntent`'s own definition of "prêt à lire".
    func suggestedEntities() async throws -> [RequestEntity] {
        let requests = try await Self.requests()
        return requests
            .filter { $0.status == .completed && $0.hasDownloadableContent }
            .prefix(5)
            .map(RequestEntity.init)
    }

    private static func requests() async throws -> [BookRequest] {
        guard let client = await IntentAuth.client() else { return [] }
        return try await RequestsService(client: client).myRequests()
    }
}
