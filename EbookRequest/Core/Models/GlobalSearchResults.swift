import Foundation

/// Slim result rows returned by `GET /api/search` — deliberately distinct from the full
/// `BookRequest`/`ReadingEntry`/`AdminUser` models since the endpoint only projects a few
/// fields; tapping a result re-fetches the full object from its owning list before pushing
/// a detail screen, since there's no by-id endpoint for any of these.
struct SearchRequestSummary: Decodable, Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let author: String
    let status: RequestStatus
    let format: RequestFormat?
    let username: String?
    let createdAt: Date?

    enum CodingKeys: String, CodingKey {
        case id = "_id"
        case title, author, status, format, username, createdAt
    }
}

struct SearchReadingSummary: Decodable, Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let author: String
    let status: ReadingStatus
    let readingProgress: Int?

    enum CodingKeys: String, CodingKey {
        case id = "_id"
        case title, author, status, readingProgress
    }
}

struct SearchUserSummary: Decodable, Identifiable, Hashable, Sendable {
    let id: String
    let username: String
    let email: String?
    let role: User.Role
    let lastActivity: Date?

    enum CodingKeys: String, CodingKey {
        case id = "_id"
        case username, email, role, lastActivity
    }
}

struct GlobalSearchResults: Decodable, Sendable {
    let demandes: [SearchRequestSummary]?
    let bibliotheque: [SearchReadingSummary]?
    let toutesLesDemandes: [SearchRequestSummary]?
    let utilisateurs: [SearchUserSummary]?

    var isEmpty: Bool {
        (demandes?.isEmpty ?? true)
            && (bibliotheque?.isEmpty ?? true)
            && (toutesLesDemandes?.isEmpty ?? true)
            && (utilisateurs?.isEmpty ?? true)
    }
}
