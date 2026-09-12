import Foundation

struct Release: Decodable, Identifiable, Hashable, Sendable {
    let id: Int
    let tag: String
    let name: String
    let body: String
    let publishedAt: Date?
    let url: String
    let prerelease: Bool
}

struct UpdateCheckResult: Decodable, Sendable {
    let currentVersion: String
    let latestVersion: String
    let updateAvailable: Bool
    let releaseUrl: String?
    let releaseName: String?
}
