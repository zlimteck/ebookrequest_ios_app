import Foundation

enum RequestStatus: String, Codable, CaseIterable, Identifiable, Hashable, Sendable {
    case pending
    case completed
    case canceled
    case reported

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .pending: return "En attente"
        case .completed: return "Terminée"
        case .canceled: return "Annulée"
        case .reported: return "Signalée"
        }
    }

    var symbolName: String {
        switch self {
        case .pending: return "clock"
        case .completed: return "checkmark.circle.fill"
        case .canceled: return "xmark.circle"
        case .reported: return "exclamationmark.triangle"
        }
    }
}
