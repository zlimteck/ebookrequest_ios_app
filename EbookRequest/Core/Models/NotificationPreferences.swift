import Foundation

struct NotificationPreferences: Codable, Equatable, Sendable {
    struct EmailPreferences: Codable, Equatable, Sendable {
        var enabled: Bool = false
        var bookCompleted: Bool = true
        var bookCanceled: Bool = true
        var adminComment: Bool = true
        var loginAlert: Bool = true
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
