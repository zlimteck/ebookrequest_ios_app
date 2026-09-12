import Foundation

/// A single volume returned by `GET /api/books/search`.
struct GoogleBookResult: Codable, Identifiable, Equatable, Sendable {
    struct VolumeInfo: Codable, Equatable, Sendable {
        struct ImageLinks: Codable, Equatable, Sendable {
            let thumbnail: String?
            let smallThumbnail: String?
        }

        let title: String
        let authors: [String]?
        let publishedDate: String?
        let description: String?
        let pageCount: Int?
        let categories: [String]?
        let imageLinks: ImageLinks?
        let language: String?
        let previewLink: String?
        let infoLink: String?
    }

    let id: String
    let volumeInfo: VolumeInfo

    var authorsText: String {
        (volumeInfo.authors ?? []).joined(separator: ", ")
    }
}

struct GoogleBooksSearchResponse: Decodable, Sendable {
    let results: [GoogleBookResult]
    let totalItems: Int?
}
