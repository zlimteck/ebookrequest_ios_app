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
    /// Shelves to push the requester's own copy to — `nil`/omitted lets the server fall back
    /// to their Calibre-Web profile's default shelf.
    var selectedShelves: [String]?
    /// Admin-only: also push a copy to these other users' shelves.
    var extraShelfTargets: [ExtraShelfTarget]?
    /// Admin-only: submit this request on behalf of another user instead of the admin's own
    /// account.
    var targetUserId: String?
}
