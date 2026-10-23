import Foundation

struct UserService {
    let client: APIClient

    private struct MeResponse: Decodable {
        let success: Bool
        let user: User
    }

    private struct OpdsTokenResponse: Decodable {
        let success: Bool
        let token: String
        let feedUrl: String
    }

    private struct StatsResponse: Decodable {
        let success: Bool
        let stats: UserStats
        let calibreEnabled: Bool
        let hardcoverEnabled: Bool
    }

    struct UserStatsResult {
        let stats: UserStats
        let calibreEnabled: Bool
        let hardcoverEnabled: Bool
    }

    private struct UpdateProfilePayload: Encodable {
        var email: String?
        var kindleEmail: String?
        var notificationPreferences: NotificationPreferencesUpdate?
        var showProfileTitle: Bool?
    }

    private struct UpdateAvatarPayload: Encodable {
        var avatar: String?
    }

    private struct AvatarResponse: Decodable {
        let success: Bool
        let avatar: String?
    }

    private struct ChangePasswordPayload: Encodable {
        let currentPassword: String
        let newPassword: String
    }

    private struct DeleteAccountPayload: Encodable { let confirmation: String }

    /// Non-admin accounts only (403 otherwise). `confirmation` must be the word "confirme".
    func deleteAccount(confirmation: String) async throws {
        let endpoint = try APIEndpoint.json("/api/users/me", method: .delete, body: DeleteAccountPayload(confirmation: confirmation), encoder: await client.jsonEncoder)
        try await client.send(endpoint)
    }

    func me() async throws -> User {
        let response: MeResponse = try await client.send(APIEndpoint(path: "/api/users/me"))
        return response.user
    }

    /// No `{success, ...}` wrapper here, unlike every other endpoint in this file — the payload
    /// is the bare `{categories, summary}` shape, decoded directly.
    func achievements() async throws -> AchievementsResponse {
        try await client.send(APIEndpoint(path: "/api/users/me/achievements"))
    }

    func stats() async throws -> UserStatsResult {
        let response: StatsResponse = try await client.send(APIEndpoint(path: "/api/users/me/stats"))
        return UserStatsResult(stats: response.stats, calibreEnabled: response.calibreEnabled, hardcoverEnabled: response.hardcoverEnabled)
    }

    /// Throws (400) if the user has no Valentine account at all — neither their own nor an
    /// enabled shared admin one. Callers should treat that as "nothing to show" (`try?`).
    func valentineQuota() async throws -> ValentineQuota {
        try await client.send(APIEndpoint(path: "/api/users/valentine/quota"))
    }

    func opdsToken() async throws -> String {
        let response: OpdsTokenResponse = try await client.send(APIEndpoint(path: "/api/users/opds-token"))
        return response.token
    }

    func regenerateOpdsToken() async throws -> String {
        let response: OpdsTokenResponse = try await client.send(
            APIEndpoint(path: "/api/users/opds-token/regenerate", method: .post, body: nil, contentType: nil)
        )
        return response.token
    }

    func readingShareConfig() async throws -> ReadingShareConfig {
        try await client.send(APIEndpoint(path: "/api/users/reading-share"))
    }

    private struct ReadingSharePayload: Encodable {
        var enabled: Bool?
        var includeNotes: Bool?
    }

    @discardableResult
    func updateReadingShare(enabled: Bool? = nil, includeNotes: Bool? = nil) async throws -> ReadingShareConfig {
        let payload = ReadingSharePayload(enabled: enabled, includeNotes: includeNotes)
        let endpoint = try APIEndpoint.json("/api/users/reading-share", method: .put, body: payload, encoder: await client.jsonEncoder)
        return try await client.send(endpoint)
    }

    private struct RegenerateReadingShareResponse: Decodable { let success: Bool; let url: String }

    func regenerateReadingShareLink() async throws -> String {
        let endpoint = APIEndpoint(path: "/api/users/reading-share/regenerate", method: .post, body: nil, contentType: nil)
        let response: RegenerateReadingShareResponse = try await client.send(endpoint)
        return response.url
    }

    @discardableResult
    func updateProfile(
        email: String? = nil,
        kindleEmail: String? = nil,
        notificationPreferences: NotificationPreferencesUpdate? = nil,
        showProfileTitle: Bool? = nil
    ) async throws -> User {
        let payload = UpdateProfilePayload(email: email, kindleEmail: kindleEmail, notificationPreferences: notificationPreferences, showProfileTitle: showProfileTitle)
        let endpoint = try APIEndpoint.json("/api/users/profile", method: .put, body: payload, encoder: await client.jsonEncoder)
        let response: MeResponse = try await client.send(endpoint)
        return response.user
    }

    @discardableResult
    func updateAvatar(base64: String?) async throws -> String? {
        let payload = UpdateAvatarPayload(avatar: base64)
        let endpoint = try APIEndpoint.json("/api/users/avatar", method: .put, body: payload, encoder: await client.jsonEncoder)
        let response: AvatarResponse = try await client.send(endpoint)
        return response.avatar
    }

    func changePassword(currentPassword: String, newPassword: String) async throws {
        let payload = ChangePasswordPayload(currentPassword: currentPassword, newPassword: newPassword)
        let endpoint = try APIEndpoint.json("/api/users/change-password", method: .put, body: payload, encoder: await client.jsonEncoder)
        try await client.send(endpoint)
    }

    /// Idempotent server-side (`User.easterEggUnlocked` just gets set to `true`) — the caller
    /// still only fires this once per device (see `AppSettingsView`'s local flag) to avoid a
    /// pointless network call on every subsequent tap of the same easter egg.
    func reportEasterEggUnlocked() async throws {
        let endpoint = APIEndpoint(path: "/api/users/me/achievements/easter-egg", method: .post, body: nil, contentType: nil)
        try await client.send(endpoint)
    }

    /// New achievement (server not yet deployed to prod as of this call being added) — same
    /// idempotent, fire-and-forget shape as `reportEasterEggUnlocked`. Deliberately not
    /// throwing-visible to the caller in practice (`ActivityView` uses `try?`): a 404 from an
    /// older/not-yet-updated server shouldn't surface an error banner on a page that otherwise
    /// works fine.
    func reportActivityVisited() async throws {
        let endpoint = APIEndpoint(path: "/api/users/me/achievements/activity-visited", method: .post, body: nil, contentType: nil)
        try await client.send(endpoint)
    }

    /// Same idempotent, fire-and-forget shape as `reportActivityVisited` — needed because the
    /// chatbot "succès" counter (`User.chatbotMessagesSent`) is normally incremented as a side
    /// effect inside `POST /api/chatbot/message`'s own handler, but `ChatbotViewModel` can also
    /// answer a message entirely on-device/via Apple's Private Cloud Compute
    /// (`AppleChatEngine`), which never calls that route — those turns used to not count toward
    /// the achievement at all. Called once per message answered that way (see
    /// `ChatbotViewModel.streamAppleReply`).
    func reportChatbotMessageSent() async throws {
        let endpoint = APIEndpoint(path: "/api/users/me/achievements/chatbot-message-sent", method: .post, body: nil, contentType: nil)
        try await client.send(endpoint)
    }
}
