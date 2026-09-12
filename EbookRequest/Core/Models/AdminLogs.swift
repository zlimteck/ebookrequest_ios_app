import Foundation

struct AdminLogEntry: Decodable, Identifiable, Hashable, Sendable {
    let id: String
    let adminUsername: String
    let action: String
    let requestTitle: String?
    let targetUser: String?
    let details: String?
    let createdAt: Date

    enum CodingKeys: String, CodingKey {
        case id = "_id"
        case adminUsername, action, requestTitle, targetUser, details, createdAt
    }

    var actionDisplayName: String {
        switch action {
        case "cancel": return "Annulation"
        case "complete": return "Complétion"
        case "delete": return "Suppression"
        case "comment": return "Commentaire"
        case "status_change": return "Changement de statut"
        case "upload": return "Envoi de fichier"
        case "resolve_report": return "Signalement résolu"
        default: return action.capitalized
        }
    }
}

struct EmailLogEntry: Decodable, Identifiable, Hashable, Sendable {
    let id: String
    let provider: String
    let to: String
    let subject: String
    let type: String
    let status: String
    let sentAt: Date
    let error: String?

    enum CodingKeys: String, CodingKey {
        case id = "_id"
        case provider, to, subject, type, status, sentAt, error
    }
}
