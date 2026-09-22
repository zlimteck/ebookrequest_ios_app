import Foundation

struct RelayPendingRequest: Decodable, Identifiable, Sendable {
    let instanceId: String
    let label: String?
    let domain: String?
    let contactEmail: String?
    let requestedAt: String?

    var id: String { instanceId }
}

struct RelayActiveInstance: Decodable, Identifiable, Sendable {
    let instanceId: String
    let label: String?
    let domain: String?
    let contactEmail: String?
    let approvedAt: String?

    var id: String { instanceId }
}
