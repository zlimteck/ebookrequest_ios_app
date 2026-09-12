import Foundation

struct AdminStats: Decodable, Equatable, Sendable {
    struct UserStats: Decodable, Equatable, Sendable {
        let total: Int
        let active: Int
        let new: Int
        let withPending: Int
    }

    struct RequestStats: Decodable, Equatable, Sendable {
        let total: Int
        let pending: Int
        let completed: Int
        let cancelled: Int
        let reported: Int
        let completionRate: Int
    }

    struct TopUser: Decodable, Identifiable, Equatable, Sendable {
        let username: String
        let total: Int
        let completed: Int
        var id: String { username }
    }

    let users: UserStats
    let requests: RequestStats
    let topUsers: [TopUser]
}

struct ServiceStatus: Decodable, Equatable, Sendable {
    let enabled: Bool?
    let connected: Bool?
    let reachable: Bool?
    let error: String?

    var isHealthy: Bool {
        (connected ?? reachable) == true
    }

    var isEnabled: Bool {
        enabled ?? true
    }
}

struct ServicesHealth: Decodable, Equatable, Sendable {
    let aiProvider: ServiceStatus?
    let flareSolverr: ServiceStatus?
    let apprise: ServiceStatus?
    let calibreWeb: ServiceStatus?
    let valentine: ServiceStatus?
    let annasArchive: ServiceStatus?
    let mcp: ServiceStatus?

    var entries: [(name: String, status: ServiceStatus?)] {
        [
            ("IA", aiProvider),
            ("FlareSolverr", flareSolverr),
            ("Apprise", apprise),
            ("Calibre-Web", calibreWeb),
            ("Valentine", valentine),
            ("Anna's Archive", annasArchive),
            ("MCP", mcp),
        ]
    }
}
