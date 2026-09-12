import Foundation

struct ChatMessage: Identifiable, Hashable, Sendable {
    enum Role: String, Sendable {
        case user, assistant
    }

    let id = UUID()
    var role: Role
    var content: String
}

struct ChatbotStatus: Decodable, Sendable {
    let available: Bool
    let reason: String?
    let remaining: Int?
    let limit: Int?
}
