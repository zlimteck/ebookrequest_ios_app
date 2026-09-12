import Foundation

/// A Google Books match offered for a request that's missing metadata (cover, description…)
/// — e.g. one created via Valentine/Fourtoutici direct-download or the Siri shortcut, which
/// only ever have a title/author, no Google Books volume attached. See
/// `GET /api/requests/:id/metadata-candidates`.
struct MetadataCandidate: Decodable, Identifiable, Hashable, Sendable {
    let googleBooksId: String
    let title: String
    let authors: String
    let thumbnail: String?
    let description: String
    let pageCount: Int?
    let publishedDate: String?

    var id: String { googleBooksId }
}
