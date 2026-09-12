import Foundation

struct UserSession: Decodable, Identifiable, Hashable, Sendable {
    let id: String
    let ip: String?
    let location: String?
    let browser: String
    let os: String
    let loginMethod: String?
    let lastActivity: Date?
    let createdAt: Date?
    let isCurrent: Bool

    enum CodingKeys: String, CodingKey {
        case id
        case ip, location, browser, os, loginMethod, lastActivity, createdAt, isCurrent
    }
}
