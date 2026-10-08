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
        case "settings_change": return "Modification de réglage"
        case "account_deleted": return "Compte supprimé"
        case "cron_run": return "Tâche automatique"
        default: return action.capitalized
        }
    }
}

struct DownloadLogEntry: Decodable, Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let author: String
    let username: String
    let connector: String
    let success: Bool
    let error: String?
    let triggeredBy: String
    /// Missing entirely (not just `null`) on log entries created before this field existed —
    /// Mongoose doesn't backfill schema defaults onto already-stored documents, only new ones.
    let searchMode: String?
    let createdAt: Date

    enum CodingKeys: String, CodingKey {
        case id = "_id"
        case title, author, username, connector, success, error, triggeredBy, searchMode, createdAt
    }

    var connectorDisplayName: String {
        switch connector {
        case "valentine": return "Valentine"
        case "annasarchive": return "Anna's Archive"
        case "fourtoutici": return "Fourtoutici"
        case "ultimzone": return "Ultim-Zone"
        case "prowlarr": return "Prowlarr"
        case "manual": return "Manuel"
        default: return connector.capitalized
        }
    }

    var searchModeDisplayName: String {
        switch searchMode {
        case "detailed", nil: return "Recherche détaillée"
        case "direct-valentine": return "Directe (Valentine)"
        case "direct-fourtoutici": return "Directe (Fourtoutici)"
        case "direct-prowlarr": return "Directe (Prowlarr)"
        case "admin-manual": return "Manuelle (admin)"
        case let other?: return other.capitalized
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
