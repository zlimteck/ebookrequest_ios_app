import Foundation

enum APIError: Error, LocalizedError, Equatable {
    case notConfigured
    case invalidURL
    case invalidResponse
    case unauthorized
    case server(status: Int, message: String)
    case decoding(String)
    case network(String)

    var errorDescription: String? {
        switch self {
        case .notConfigured:
            return "L'application n'est pas connectée à un serveur."
        case .invalidURL:
            return "L'URL du serveur est invalide."
        case .invalidResponse:
            return "Réponse du serveur invalide."
        case .unauthorized:
            return "Session expirée ou token invalide."
        case .server(_, let message):
            return message
        case .decoding:
            return "Impossible de lire la réponse du serveur."
        case .network(let message):
            return message
        }
    }

    static func == (lhs: APIError, rhs: APIError) -> Bool {
        switch (lhs, rhs) {
        case (.notConfigured, .notConfigured), (.invalidURL, .invalidURL),
             (.invalidResponse, .invalidResponse), (.unauthorized, .unauthorized):
            return true
        case let (.server(ls, lm), .server(rs, rm)):
            return ls == rs && lm == rm
        case let (.decoding(l), .decoding(r)):
            return l == r
        case let (.network(l), .network(r)):
            return l == r
        default:
            return false
        }
    }
}
