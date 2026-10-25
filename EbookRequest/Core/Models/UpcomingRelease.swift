import Foundation

/// Config for the whole feature (issue #52, backend) — `GET /api/upcoming-releases/config`,
/// readable by any signed-in user (not admin-only), same convention as `AuthorFollowConfig`, to
/// hide the nav entry when an admin has disabled it instance-wide.
struct UpcomingReleasesConfig: Decodable, Equatable, Sendable {
    let enabled: Bool
}

/// Admin round-trip (`GET`/`PUT /api/admin/upcoming-releases/config`) — `hardcoverLanguage`
/// only ever filters the Hardcover source (confirmed server-side: BnF has no language field,
/// it's entirely French-only by construction), valid values `"all"`/`"fr"`/`"en"` per the
/// server's own validation.
struct UpcomingReleasesAdminConfig: Codable, Equatable, Sendable {
    var enabled: Bool
    var hardcoverLanguage: String
}

enum UpcomingReleaseSource: String, CaseIterable, Identifiable, Codable, Sendable {
    case bnf, hardcover

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .bnf: return "BnF"
        case .hardcover: return "Hardcover"
        }
    }
}

enum UpcomingReleasesSort: String, CaseIterable, Identifiable, Sendable {
    case date, title

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .date: return "Date de sortie"
        case .title: return "Titre"
        }
    }
}

/// One row of `GET /api/upcoming-releases` — global "à paraître" cache, never tied to a followed
/// author (unlike `AuthorReleaseNotification`), aggregated from the BnF RSS feed and Hardcover.
struct UpcomingRelease: Decodable, Identifiable, Hashable, Sendable {
    let id: String
    let source: UpcomingReleaseSource
    let title: String
    let author: String
    let publisher: String
    let genre: String
    let releaseDate: Date
    let coverUrl: String
    let link: String

    enum CodingKeys: String, CodingKey {
        case id = "_id"
        case source, title, author, publisher, genre, releaseDate, coverUrl, link
    }
}

struct UpcomingReleasesResponse: Decodable, Sendable {
    struct SourceCounts: Decodable, Sendable {
        let all: Int
        let bnf: Int
        let hardcover: Int
    }

    let items: [UpcomingRelease]
    let total: Int
    let page: Int
    let pages: Int
    let sourceCounts: SourceCounts
}
