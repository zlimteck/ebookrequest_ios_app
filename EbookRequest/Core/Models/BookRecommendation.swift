import Foundation

struct BookRecommendation: Codable, Identifiable, Hashable {
    let id: String
    let title: String
    let author: String
    let reason: String
    let genre: String
    let thumbnail: String?
    let link: String?
    let description: String?
}

struct RecommendationsResponse: Decodable {
    let success: Bool
    let aiEnabled: Bool?
    let recommendations: [BookRecommendation]
    let cached: Bool?
    let generatedAt: Date?
    let message: String?
    let regenerationsUsed: Int?
    let regenerationsMax: Int?
    let regenerationsRemaining: Int?
    let windowResetAt: Date?
    let totalRequests: Int?
}
