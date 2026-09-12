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

/// Response of `POST /api/requests/direct-download` — creates the request and attempts the
/// download synchronously. `success: false` means the request was created (`request.status`
/// stays `pending`) but the immediate download attempt failed; it can be retried later like
/// any other pending request.
struct DirectDownloadResult: Decodable, Sendable {
    let success: Bool
    let error: String?
    let request: BookRequest
}
