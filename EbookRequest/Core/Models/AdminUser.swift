import Foundation

/// Slim `User` projection returned by `/api/admin/users` — different field set than
/// `/api/users/me`, so this is deliberately its own model rather than reusing `User`.
struct AdminUser: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let username: String
    let email: String?
    let role: User.Role
    let emailVerified: Bool?
    var isActive: Bool?
    let createdAt: Date?
    let lastLogin: Date?
    let lastActivity: Date?
    let requestLimit: Int?
    let requestLimitDays: Int?

    enum CodingKeys: String, CodingKey {
        case id = "_id"
        case username, email, role, emailVerified, isActive, createdAt
        case lastLogin, lastActivity, requestLimit, requestLimitDays
    }

    var isAdmin: Bool { role == .admin }
    var isActiveResolved: Bool { isActive != false }
}
