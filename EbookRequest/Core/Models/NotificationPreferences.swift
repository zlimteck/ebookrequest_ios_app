import Foundation

struct NotificationPreferences: Codable, Equatable, Sendable {
    struct EmailPreferences: Codable, Equatable, Sendable {
        var enabled: Bool = false
        var bookCompleted: Bool = true
        var bookCanceled: Bool = true
        var adminComment: Bool = true
        var loginAlert: Bool = true
        /// Added server-side in 1.6.4 ("date de sortie atteinte" cron) — absent on older
        /// instances, so decoded leniently rather than failing the whole user payload.
        var bookReleased: Bool = true

        init() {}

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            enabled = try container.decodeIfPresent(Bool.self, forKey: .enabled) ?? false
            bookCompleted = try container.decodeIfPresent(Bool.self, forKey: .bookCompleted) ?? true
            bookCanceled = try container.decodeIfPresent(Bool.self, forKey: .bookCanceled) ?? true
            adminComment = try container.decodeIfPresent(Bool.self, forKey: .adminComment) ?? true
            loginAlert = try container.decodeIfPresent(Bool.self, forKey: .loginAlert) ?? true
            bookReleased = try container.decodeIfPresent(Bool.self, forKey: .bookReleased) ?? true
        }
    }

    struct PushPreferences: Codable, Equatable, Sendable {
        var enabled: Bool = true
    }

    struct KindlePreferences: Codable, Equatable, Sendable {
        var enabled: Bool = false
    }

    var email = EmailPreferences()
    var push = PushPreferences()
    var kindle = KindlePreferences()
}

/// Partial update payload — only non-nil sub-objects are sent, letting the server's
/// deep-merge-by-sub-object logic leave the rest untouched.
struct NotificationPreferencesUpdate: Encodable {
    var email: NotificationPreferences.EmailPreferences?
    var push: NotificationPreferences.PushPreferences?
    var kindle: NotificationPreferences.KindlePreferences?
}
