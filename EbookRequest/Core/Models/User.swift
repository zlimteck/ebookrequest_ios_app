import Foundation

struct User: Codable, Identifiable, Equatable, Sendable {
    enum Role: String, Codable, Hashable, Sendable {
        case admin
        case user
    }

    struct TwoFactorStatus: Codable, Equatable, Sendable {
        let enabled: Bool
    }

    let id: String
    let username: String
    let email: String?
    let role: Role
    let emailVerified: Bool?
    let kindleEmail: String?
    let avatar: String?
    let createdAt: Date?
    let updatedAt: Date?
    let twoFactor: TwoFactorStatus?
    let notificationPreferences: NotificationPreferences?
    /// Whether the cosmetic title (highest achievement tier reached) shows next to the username
    /// on the profile card — defaults to `true` server-side, so a missing key still reads as "on".
    let showProfileTitle: Bool?

    var isAdmin: Bool { role == .admin }

    /// The web app stores `avatar` as a data URI (`data:image/png;base64,...`) set via
    /// `PUT /api/users/avatar`, not a URL — so it can't be loaded with `AsyncImage(url:)`.
    var avatarImageData: Data? {
        guard let avatar, !avatar.isEmpty, let commaIndex = avatar.firstIndex(of: ",") else { return nil }
        return Data(base64Encoded: String(avatar[avatar.index(after: commaIndex)...]))
    }

    enum CodingKeys: String, CodingKey {
        case id = "_id"
        case username, email, role, emailVerified, kindleEmail, avatar, createdAt, updatedAt, twoFactor, notificationPreferences, showProfileTitle
    }
}
