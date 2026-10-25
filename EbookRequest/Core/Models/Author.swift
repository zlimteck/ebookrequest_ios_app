import Foundation

/// Config for the whole feature (issue #48, backend) — `GET /api/authors/config`, readable by
/// any signed-in user (not admin-only) so the screen can hide itself when disabled instance-wide.
struct AuthorFollowConfig: Decodable, Equatable, Sendable {
    let enabled: Bool
    let maxAuthorsPerUser: Int
}

/// Same shape as `AuthorFollowConfig`, but `Codable` (not just `Decodable`) for the admin
/// read/write round-trip (`GET`/`PUT /api/admin/author-follow/config`) — kept as a separate type
/// rather than reused, since the admin and user-facing configs are conceptually different
/// requests even though they happen to share a shape today.
struct AuthorFollowAdminConfig: Codable, Equatable, Sendable {
    var enabled: Bool
    var maxAuthorsPerUser: Int
}

/// One result of `GET /api/authors/search?q=...` — identity is the Open Library key
/// (`OL123A`), never the name alone (fragile against homonyms, per the server's own doc comment).
struct AuthorSearchResult: Decodable, Identifiable, Hashable, Sendable {
    let openLibraryKey: String
    let name: String
    let topWork: String
    let workCount: Int
    let photoUrl: String?

    var id: String { openLibraryKey }
}

/// One row of `GET /api/authors/me/followed`.
struct FollowedAuthor: Decodable, Identifiable, Hashable, Sendable {
    let openLibraryKey: String
    let name: String
    let photoUrl: String?
    let bio: String?
    var autoRequest: Bool
    let followedAt: Date?

    var id: String { openLibraryKey }
}

/// One suggestion of `GET/POST /api/authors/suggestions*` — same shape as `AuthorSearchResult`
/// plus a `reason` ("Déjà dans vos demandes" or an AI-generated one), same cache + 3-per-7-days
/// regeneration quota as `BookRecommendation`.
struct AuthorSuggestion: Decodable, Identifiable, Hashable, Sendable {
    let openLibraryKey: String
    let name: String
    let topWork: String?
    let workCount: Int?
    let photoUrl: String?
    let reason: String?

    var id: String { openLibraryKey }
}

struct AuthorSuggestionsResponse: Decodable, Sendable {
    let suggestions: [AuthorSuggestion]
    let regenerationsUsed: Int?
    let regenerationsMax: Int?
    let regenerationsRemaining: Int?
    let windowResetAt: Date?
    let cached: Bool?
}

/// One row of `GET /api/authors/recent-releases` — a plain `Notification` document
/// (`type: 'new_author_release'`) kept in base so the "Dernières sorties" feed survives even
/// after the push/email that announced it is long gone.
struct AuthorReleaseNotification: Decodable, Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let author: String
    let message: String?
    let createdAt: Date?

    enum CodingKeys: String, CodingKey {
        case id = "_id"
        case title, author, message, createdAt
    }
}
