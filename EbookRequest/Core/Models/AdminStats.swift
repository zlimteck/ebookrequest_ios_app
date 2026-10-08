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

    struct WeeklyCount: Decodable, Identifiable, Equatable, Sendable {
        let label: String
        let count: Int
        var id: String { label }
    }

    /// Server field name is `aiRequests`, kept as `AIStats` here for clarity in Swift.
    struct AIStats: Decodable, Equatable, Sendable {
        let total: Int
        let successful: Int
        let failed: Int
        let currentProvider: String?
        let currentModel: String?
        let avgResponseTime: Int
        let successRate: Int
    }

    /// Automatic downloads via the Valentine connector — shown as "Téléchargements
    /// automatiques" on the web dashboard.
    struct AutoDownloadStats: Decodable, Equatable, Sendable {
        let total: Int
        let thisWeek: Int
        let successRate: Int
        let stuck: Int
    }

    struct UploadsStats: Decodable, Equatable, Sendable {
        let totalSize: Int
        let fileCount: Int
    }

    let users: UserStats
    let requests: RequestStats
    let topUsers: [TopUser]
    let requestsByWeek: [WeeklyCount]
    let aiRequests: AIStats
    let valentine: AutoDownloadStats
    let uploads: UploadsStats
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
    let fourtoutici: ServiceStatus?
    let ultimZone: ServiceStatus?
    let prowlarr: ServiceStatus?

    var entries: [(name: String, status: ServiceStatus?)] {
        [
            ("IA", aiProvider),
            ("FlareSolverr", flareSolverr),
            ("Apprise", apprise),
            ("Calibre-Web", calibreWeb),
            ("Valentine", valentine),
            ("Anna's Archive", annasArchive),
            ("Fourtoutici", fourtoutici),
            ("Ultim-Zone", ultimZone),
            ("Prowlarr", prowlarr),
            ("MCP", mcp),
        ]
    }
}
