import Foundation

/// `GET /api/users/valentine/quota` — Valentine's own remaining-downloads quota (parsed from
/// their HTML, `remaining`/`total` can be `nil` if the page's markup didn't match), plus,
/// when the shared admin account is in use, this user's own slice of it (`personalLimit`).
struct ValentineQuota: Decodable, Sendable {
    struct PersonalLimit: Decodable, Sendable {
        let limit: Int
        let used: Int
        let remaining: Int
        let days: Int

        var unlimited: Bool { limit < 0 }
        var progress: Double { unlimited ? 0 : min(1, Double(used) / Double(max(limit, 1))) }
    }

    let remaining: Int?
    let total: Int?
    let label: String?
    /// `"own"` if this user has their own configured Valentine account, `"admin"` if they're
    /// using the shared admin account (in which case `personalLimit` may be set).
    let source: String
    let personalLimit: PersonalLimit?
}
