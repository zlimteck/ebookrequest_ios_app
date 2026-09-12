import Foundation

struct Passkey: Decodable, Identifiable, Hashable, Sendable {
    let credentialID: String
    var name: String
    let createdAt: Date?
    let transports: [String]?

    var id: String { credentialID }
}
