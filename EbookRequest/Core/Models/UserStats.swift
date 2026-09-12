import Foundation

struct UserStats: Decodable, Equatable, Sendable {
    let total: Int
    let pending: Int
    let completed: Int
    let canceled: Int
    let reported: Int
    let downloaded: Int
    let completionRate: Int
}
