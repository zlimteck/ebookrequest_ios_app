import Foundation

/// `GET/PUT /api/users/reading-share` — public, no-account-needed read-only page of the user's
/// reading library (issue #39, "façon Letterboxd/Goodreads"). `url` is `nil` until first enabled
/// (the server only generates a token then, not eagerly on account creation).
struct ReadingShareConfig: Decodable {
    let enabled: Bool
    let includeNotes: Bool
    let url: String?
}
