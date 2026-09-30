import Foundation

/// `GET /api/requests/activity` — the instance's public activity feed (recently completed
/// requests, every user's, anonymized: no username anywhere in the payload — see the server's
/// own comment on issue #40). Admin-disableable app-wide via `/api/connectors/activity-feed`;
/// `enabled: false` still returns `200` with empty `items`/no `stats`, not an error.
struct ActivityFeedResponse: Decodable {
    let enabled: Bool
    let items: [ActivityItem]
    let total: Int
    let page: Int
    let pages: Int
    let stats: ActivityStats?
}

enum ActivityOrigin: String, Decodable {
    case auto
    case manual

    var displayName: String {
        switch self {
        case .auto: return "Automatique"
        case .manual: return "Manuel (admin)"
        }
    }
}

struct ActivityItem: Decodable, Identifiable, Hashable {
    let title: String
    let author: String
    let thumbnail: String
    let completedAt: Date
    let category: RequestCategory
    /// Kept as a raw string (not `RequestFormat`) — the server sends whatever was recorded on
    /// the request, which can be empty, and there's nothing else done with it besides display.
    let format: String
    let origin: ActivityOrigin

    var id: String { "\(title)-\(completedAt.timeIntervalSince1970)" }
}

struct ActivityDailyTrendPoint: Decodable, Hashable {
    let date: String
    let count: Int

    /// The server sends `"yyyy-MM-dd"` — parsed once here rather than in the view, so a chart
    /// axis doesn't need to know the server's date format.
    var parsedDate: Date? {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.timeZone = TimeZone(identifier: "UTC")
        return formatter.date(from: date)
    }
}

struct ActivityBestMonth: Decodable, Hashable {
    let month: String
    let count: Int

    /// `"yyyy-MM"` → "septembre 2026", French/long — matches the web app's own `formatMonth`.
    var displayName: String {
        let parts = month.split(separator: "-")
        guard parts.count == 2, let year = Int(parts[0]), let monthNumber = Int(parts[1]) else { return month }
        var components = DateComponents()
        components.year = year
        components.month = monthNumber
        components.day = 1
        guard let date = Calendar.current.date(from: components) else { return month }
        return date.formatted(.dateTime.month(.wide).year().locale(Locale(identifier: "fr_FR")))
    }
}

struct ActivityStats: Decodable {
    let totalCompleted: Int
    let completedThisMonth: Int
    let byCategory: [String: Int]
    let dailyTrend: [ActivityDailyTrendPoint]
    let bestMonth: ActivityBestMonth?
    let byConnector: [String: Int]
    let manualCount: Int

    /// Same "auto vs. manuel" simplification as the web app — no per-connector breakdown
    /// (Valentine/Anna's Archive/…) shown to non-admin users, only the two entries that matter
    /// to them.
    var originBreakdown: [(origin: ActivityOrigin, count: Int)] {
        let autoCount = byConnector.values.reduce(0, +)
        return [(.auto, autoCount), (.manual, manualCount)].filter { $0.count > 0 }
    }

    var categoryBreakdown: [(category: RequestCategory, count: Int)] {
        byCategory.compactMap { key, count in
            guard count > 0, let category = RequestCategory(rawValue: key) else { return nil }
            return (category, count)
        }
    }

    var topCategory: RequestCategory? {
        byCategory.filter { $0.value > 0 }.max { $0.value < $1.value }.flatMap { RequestCategory(rawValue: $0.key) }
    }
}
