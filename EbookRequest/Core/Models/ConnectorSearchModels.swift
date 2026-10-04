import Foundation

/// Wraps every `GET /api/connectors/*/search` response — the server always returns 200 (even on
/// failure) so the admin UI can tell "no results" apart from "source unreachable"/"disabled"
/// rather than losing that distinction behind a generic error.
struct ConnectorSearchResponse<Result: Decodable & Sendable>: Decodable, Sendable {
    let results: [Result]
    let disabled: Bool?
    let unavailable: Bool?
    let error: String?
    /// Anna's Archive only: a link the admin can open themselves when the anti-bot challenge
    /// blocks the server (their browser passes it, no automated solver does).
    let manualSearchUrl: String?
}

struct ConnectorValentineQuota: Decodable, Sendable {
    let remaining: Int?
    let total: Int?
    let error: String?
}

struct AdminValentineSearchResult: Decodable, Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let url: String
    let author: String?
    let cover: String?
    let size: String?
    let valentineUrl: String?
}

/// Shared shape for Anna's Archive and LibGen results — the server itself reuses this shape
/// (and the `annaUrl` field name) for LibGen since both download the same way, through
/// `POST /api/connectors/annasarchive/download`.
struct AdminMirrorSearchResult: Decodable, Identifiable, Hashable, Sendable {
    let md5: String
    let title: String
    let author: String?
    let cover: String?
    let format: String?
    let size: String?
    let lang: String?
    let year: String?
    let annaUrl: String?

    var id: String { md5 }
}

struct AdminFourtouticiSearchResult: Decodable, Identifiable, Hashable, Sendable {
    let fileId: String
    let title: String
    let author: String?
    let altTitle: String?
    let altAuthor: String?
    let cover: String?
    let format: String?
    let size: String?
    let lang: String?
    let year: String?
    let category: String?

    var id: String { fileId }

    enum CodingKeys: String, CodingKey {
        case fileId, title, author, altTitle, altAuthor, cover, format, size, lang, year, category
    }

    /// `fileId` (`f.file_id` server-side) isn't guaranteed to come back as a JSON string —
    /// accepts either.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        if let stringId = try? container.decode(String.self, forKey: .fileId) {
            fileId = stringId
        } else {
            fileId = String(try container.decode(Int.self, forKey: .fileId))
        }
        title = try container.decode(String.self, forKey: .title)
        author = try container.decodeIfPresent(String.self, forKey: .author)
        altTitle = try container.decodeIfPresent(String.self, forKey: .altTitle)
        altAuthor = try container.decodeIfPresent(String.self, forKey: .altAuthor)
        cover = try container.decodeIfPresent(String.self, forKey: .cover)
        format = try container.decodeIfPresent(String.self, forKey: .format)
        size = try container.decodeIfPresent(String.self, forKey: .size)
        lang = try container.decodeIfPresent(String.self, forKey: .lang)
        year = try container.decodeIfPresent(String.self, forKey: .year)
        category = try container.decodeIfPresent(String.self, forKey: .category)
    }
}

/// `GET /api/connectors/ultimzone/search` — a forum that only lists links to third-party
/// hosts, never files of its own: no `md5`/`format`/`size`/download, just enough to open the
/// topic (`annaUrl` is the server's field name, reused from the Anna's Archive/LibGen shape it
/// was copy-adapted from — it's really just "the link to open", not an Anna's Archive URL).
struct AdminUltimZoneSearchResult: Decodable, Identifiable, Hashable, Sendable {
    let topicId: String
    let title: String
    let category: String?
    let annaUrl: String?

    var id: String { topicId }
}
