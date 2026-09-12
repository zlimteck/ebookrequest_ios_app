import Foundation

struct Invitation: Decodable, Identifiable, Hashable, Sendable {
    enum Status: String, Codable, Hashable, Sendable {
        case pending, accepted, expired, canceled
    }

    let id: String
    let email: String
    let status: Status
    let invitedByUsername: String?
    let expiresAt: Date
    let acceptedAt: Date?
    let createdAt: Date

    enum CodingKeys: String, CodingKey {
        case id = "_id"
        case email, status, invitedByUsername, expiresAt, acceptedAt, createdAt
    }
}

struct InvitationCode: Decodable, Identifiable, Hashable, Sendable {
    let id: String
    let code: String
    let maxUses: Int
    let usedCount: Int
    var isActive: Bool
    let expiresAt: Date?
    let createdByUsername: String?
    let createdAt: Date

    enum CodingKeys: String, CodingKey {
        case id = "_id"
        case code, maxUses, usedCount, isActive, expiresAt, createdByUsername, createdAt
    }

    var isExhausted: Bool {
        maxUses > 0 && usedCount >= maxUses
    }

    var isExpired: Bool {
        guard let expiresAt else { return false }
        return expiresAt < Date()
    }
}
