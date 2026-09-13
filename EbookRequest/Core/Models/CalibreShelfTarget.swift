import Foundation

/// One Calibre-Web-enabled user an admin can push additional copies to, alongside their
/// configured shelves — from `GET /api/requests/calibre/shelf-targets` (admin-only).
struct CalibreShelfTargetUser: Decodable, Identifiable, Equatable, Sendable {
    let id: String
    let username: String
    let shelves: [CalibreShelf]

    enum CodingKeys: String, CodingKey {
        case id = "_id"
        case username
        case shelves
    }
}

/// One admin-selected "also push to this user's shelves" target, sent as part of
/// `extraShelfTargets` when creating or direct-downloading a request.
struct ExtraShelfTarget: Encodable, Equatable, Sendable {
    let userId: String
    let shelves: [String]
}
