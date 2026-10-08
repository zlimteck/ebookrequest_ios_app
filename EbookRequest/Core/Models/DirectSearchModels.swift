import Foundation

/// A title-mode Valentine result (`GET /api/requests/direct-search?mode=title`) — no
/// cover/size (direct search is deliberately unenriched for speed; `cover`/`size` are always
/// null server-side here, see `addValentineUrls` in `valentineService.js`).
struct ValentineTitleResult: Decodable, Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let url: String
    let author: String?
}

/// An author or série match (`GET /api/requests/direct-search?mode=author|series`) — the
/// first of two steps; tapping one lists its books via `ValentineListingBook`.
struct ValentineMatch: Decodable, Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let url: String
    let hint: String?
}

/// A book listed on an author's or série's page (`GET /api/requests/direct-search-books`).
struct ValentineListingBook: Decodable, Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let author: String?
    let slug: String
}

struct FourtouticiResult: Decodable, Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let author: String?
    /// Fourtoutici doesn't guarantee a "title – author" order — the server sends both
    /// orientations so the UI can offer to swap if the guessed one looks wrong.
    let altTitle: String?
    let altAuthor: String?
    let category: String?
}

/// A torrent/NZB release from `GET /api/requests/prowlarr-search` — flat like Fourtoutici (no
/// author/série page to browse), but torrent-only (NZB results are filtered out server-side,
/// never downloadable by this app's flow) and carrying the extra fields needed to grab it
/// (`guid`/`indexerId`/`downloadUrl`). `author` is always empty here — real scene releases
/// rarely isolate it reliably, the server only attempts extraction once the request is actually
/// created (see `parseSceneReleaseTitle`), from `title` itself.
struct ProwlarrResult: Decodable, Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let author: String?
    let guid: String
    let indexerId: Int
    let indexer: String?
    let downloadUrl: String
    let size: Int?
    let seeders: Int?
}

/// Response of `POST /api/requests/direct-download` — creates the request and attempts the
/// download synchronously. `success: false` means the request was created (`request.status`
/// stays `pending`) but the immediate download attempt failed; it can be retried later like
/// any other pending request. `async: true` (Prowlarr only) means the torrent grab was launched
/// but hasn't finished — the request stays `pending`, completed later by the server's own
/// polling cron, not by this call.
struct DirectDownloadResult: Decodable, Sendable {
    let success: Bool
    let error: String?
    let request: BookRequest
    /// `async` is a Swift reserved word, so the matching JSON key is decoded into `isAsync`.
    var isAsync: Bool = false

    enum CodingKeys: String, CodingKey {
        case success, error, request
        case isAsync = "async"
    }
}
