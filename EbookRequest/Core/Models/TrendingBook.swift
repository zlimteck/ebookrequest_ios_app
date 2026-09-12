import Foundation

enum TrendingCategory: String, CaseIterable, Identifiable, Sendable {
    case all, thriller, romance, sf, bd, fantasy, literary

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .all: return "Toutes"
        case .thriller: return "Thriller"
        case .romance: return "Romance"
        case .sf: return "Science-fiction"
        case .bd: return "BD"
        case .fantasy: return "Fantasy"
        case .literary: return "Littéraire"
        }
    }
}

struct TrendingBook: Decodable, Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let author: String
    let thumbnail: String?
    let description: String
    let pageCount: Int?
    let link: String?
    let trendingRank: Int

    enum CodingKeys: String, CodingKey {
        case id, title, author, thumbnail, description, pageCount, link
        case trendingRank = "trending_rank"
    }
}
