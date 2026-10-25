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

    /// Ebook storage footprint only (as of 2026-10-16: `getUploadsStats()` on the server switched
    /// from walking the whole `uploads/` folder, which also held backups/avatars/temp files, to
    /// `getStorageStats()` — the same mode-aware function `BookStorageStats` uses), so this is
    /// accurate for whichever storage mode (local/WebDAV/S3) is active, unlike before.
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
    /// Only populated by `bnfFeed` today (announcement count from the last successful parse,
    /// per the server's own comment: a feed that answers 200 but parses to 0 items counts as
    /// unhealthy, not just "connected with count 0") — kept generic/optional on the shared
    /// `ServiceStatus` type rather than a one-off field, so any future entry that wants to show
    /// a count picks this up for free.
    let count: Int?

    var isHealthy: Bool {
        (connected ?? reachable) == true
    }

    var isEnabled: Bool {
        enabled ?? true
    }
}

/// `GET /api/admin/health`'s `bookStorage` field — `connected: null`/`mode: "local"` means the
/// check was skipped entirely (local disk, nothing to verify), not an unhealthy state, so this
/// is deliberately excluded from `ServicesHealth.entries` when `mode == "local"` rather than
/// shown as a false "down" status.
struct BookStorageHealthStatus: Decodable, Equatable, Sendable {
    let mode: String
    let connected: Bool?
    let url: String?
    let error: String?
}

/// One entry of `GET /api/admin/health`'s `remoteBackupDestinations` array — one per enabled
/// remote backup destination (`BackupDestination`), each checked independently.
struct RemoteBackupDestinationHealth: Decodable, Identifiable, Equatable, Sendable {
    let id: String
    let type: String
    let label: String
    let connected: Bool
    let target: String?
    let error: String?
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
    /// Not deployed to prod yet as of 2026-10-16 — field name guessed by convention (matches
    /// `fourtoutici`), double-check against the server once it's actually live if the badge
    /// never lights up.
    let libgen: ServiceStatus?
    let prowlarr: ServiceStatus?
    let googleBooks: ServiceStatus?
    let hardcover: ServiceStatus?
    let proxy: ServiceStatus?
    let downloadClient: ServiceStatus?
    let emailProvider: ServiceStatus?
    let rss: ServiceStatus?
    /// BnF "Nouveautés Éditeurs" RSS feed (issue #52, "Prochaines sorties") — `count` is the
    /// number of announcements parsed from the feed on this check.
    let bnfFeed: ServiceStatus?
    let bookStorage: BookStorageHealthStatus?
    let remoteBackupDestinations: [RemoteBackupDestinationHealth]?

    var entries: [(name: String, status: ServiceStatus?)] {
        var result: [(name: String, status: ServiceStatus?)] = [
            ("IA", aiProvider),
            ("FlareSolverr", flareSolverr),
            ("Apprise", apprise),
            ("Calibre-Web", calibreWeb),
            ("Valentine", valentine),
            ("Anna's Archive", annasArchive),
            ("LibGen", libgen),
            ("Fourtoutici", fourtoutici),
            ("Ultim-Zone", ultimZone),
            ("Prowlarr", prowlarr),
            ("Google Books", googleBooks),
            ("Hardcover", hardcover),
            ("Proxy", proxy),
            ("Client de téléchargement", downloadClient),
            ("Fournisseur email", emailProvider),
            ("Flux RSS", rss),
            ("BnF Nouveautés Éditeurs", bnfFeed),
            ("MCP", mcp),
        ]
        if let bookStorage, bookStorage.mode != "local" {
            result.append((
                "Stockage ebooks (\(bookStorage.mode.uppercased()))",
                ServiceStatus(enabled: true, connected: bookStorage.connected, reachable: nil, error: bookStorage.error, count: nil)
            ))
        }
        for destination in remoteBackupDestinations ?? [] {
            result.append((
                "Sauvegarde : \(destination.label)",
                ServiceStatus(enabled: true, connected: destination.connected, reachable: nil, error: destination.error, count: nil)
            ))
        }
        return result
    }
}
