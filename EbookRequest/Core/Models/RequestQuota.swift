import Foundation

struct RequestQuota: Codable, Equatable, Sendable {
    let limit: Int
    let used: Int
    let remaining: Int?
    let days: Int
    let unlimited: Bool

    var progress: Double {
        guard !unlimited, limit > 0 else { return 0 }
        return min(1, Double(used) / Double(limit))
    }
}
