import Foundation

/// Slim projection of `BookRequest` returned by `/api/notifications/*` — the server only
/// `.select()`s a handful of fields, so this can't reuse the full `BookRequest` model.
struct RequestNotificationRef: Decodable, Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let author: String
    let updatedAt: Date?
    let cancelReason: String?
    let adminComment: String?
    let comments: [RequestComment]?

    enum CodingKeys: String, CodingKey {
        case id = "_id"
        case title, author, updatedAt, cancelReason, adminComment, comments
    }
}

struct StandaloneNotificationRef: Decodable, Identifiable, Hashable, Sendable {
    let id: String
    let type: String
    let title: String
    let author: String?
    let message: String?
    let createdAt: Date?

    enum CodingKeys: String, CodingKey {
        case id = "_id"
        case type, title, author, message, createdAt
    }
}

/// One row of `GET /api/notifications/history` (or, minus `seen`/`date`, of `/unseen`) —
/// either a flag on a `BookRequest` (`completed`/`canceled`/`adminComment`) or a standalone
/// `Notification` document (`deleted`/`resolved`/`request_completed`/...).
struct NotificationItem: Decodable, Identifiable, Hashable, Sendable {
    let type: String
    let request: RequestNotificationRef?
    let notification: StandaloneNotificationRef?
    var seen: Bool
    let date: Date?

    var id: String { "\(type)-\(request?.id ?? notification?.id ?? "unknown")" }

    var title: String {
        request?.title ?? notification?.title ?? "Notification"
    }

    var subtitle: String {
        switch type {
        case "completed":
            return "Votre livre est disponible."
        case "canceled":
            let reason = request?.cancelReason ?? ""
            return reason.isEmpty ? "Votre demande a été annulée." : reason
        case "adminComment":
            var comment = request?.adminComment ?? ""
            if comment.isEmpty {
                let lastAdminComment = request?.comments?.last { $0.role == .admin }
                comment = lastAdminComment?.text ?? ""
            }
            return comment.isEmpty ? "Nouveau message de l'administrateur." : comment
        default:
            return notification?.message ?? ""
        }
    }

    var symbolName: String {
        switch type {
        case "completed", "request_completed", "resolved": return "checkmark.circle.fill"
        case "canceled": return "xmark.circle"
        case "adminComment": return "bubble.left.fill"
        case "deleted": return "trash"
        case "new_author_release": return "person.2.fill"
        default: return "bell"
        }
    }
}
