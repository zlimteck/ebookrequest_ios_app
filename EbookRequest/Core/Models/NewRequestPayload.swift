import Foundation

/// Body for `POST /api/requests`.
struct NewRequestPayload: Encodable, Sendable {
    let title: String
    let author: String
    let link: String
    let thumbnail: String?
    let description: String?
    let pageCount: Int?
    let publishedDate: String?
    let format: RequestFormat
    let category: RequestCategory
}
