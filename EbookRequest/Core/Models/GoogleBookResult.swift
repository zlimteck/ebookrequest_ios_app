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

        /// "2021 · 320 p." — same format/wording as the web app's own `GoogleBooksSearch.jsx`
        /// (`new Date(publishedDate).getFullYear()` + `` ` · ${pageCount} p.` ``). Parses just the
        /// leading 4-digit year out of `publishedDate` rather than going through `Date`/ISO8601
        /// parsing — Google Books returns bare years ("2021"), year-month ("2021-03") and full
        /// dates interchangeably, and a bare "2021" isn't a valid ISO8601 date string on its own.
        var metaText: String? {
            let year = publishedDate?.prefix(4)
            let yearIsValid = year.map { $0.count == 4 && $0.allSatisfy(\.isNumber) } ?? false
            var parts: [String] = []
            if yearIsValid, let year { parts.append(String(year)) }
            if let pageCount, pageCount > 0 { parts.append("\(pageCount) p.") }
            return parts.isEmpty ? nil : parts.joined(separator: " · ")
        }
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
