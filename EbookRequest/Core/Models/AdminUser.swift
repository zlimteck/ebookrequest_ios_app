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
    /// Per-user limit on downloads via the shared admin Valentine account (`-1` = unlimited,
    /// default 5/7 days) — has no effect for a user with their own configured Valentine
    /// account, and never applies to admins. See `NewRequestViewModel`'s Valentine quota display.
    let valentineDirectLimit: Int?
    let valentineDirectLimitDays: Int?
    /// Per-user limit on `POST /api/requests/:id/send-email` (any address, `-1` = unlimited,
    /// default 10/7 days) — protects the instance's shared mail server from abuse, never applies
    /// to admins.
    let emailSendLimit: Int?
    let emailSendLimitDays: Int?

    enum CodingKeys: String, CodingKey {
        case id = "_id"
        case username, email, role, emailVerified, isActive, createdAt
        case lastLogin, lastActivity, requestLimit, requestLimitDays
        case valentineDirectLimit, valentineDirectLimitDays
        case emailSendLimit, emailSendLimitDays
    }

    var isAdmin: Bool { role == .admin }
    var isActiveResolved: Bool { isActive != false }
}

/// `GET /api/admin/user-stats/:userId` — request counts for one user, shown in the admin edit
/// screen. `recentCount` (last 30 days) isn't surfaced in the UI yet, kept for parity with the
/// server response.
struct AdminUserStats: Decodable, Sendable {
    let total: Int
    let pending: Int
    let completed: Int
    let recentCount: Int
}
