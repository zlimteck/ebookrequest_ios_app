import Foundation

/// What the widget needs to render. Written by the main app (`ProfileViewModel`/
/// `WidgetSnapshotUpdater`) after it loads matching data, read by the widget extension's
/// timeline provider — the only channel between them, since the widget runs in its own process
/// with no access to the app's `APIClient`/`SessionManager`. Kept intentionally small: this
/// crosses the App Group boundary via `UserDefaults`, not a place for large payloads.
struct WidgetSnapshot: Codable {
    /// A book actually being read (`ReadingEntry.id`, not the request id — the widget deep-links
    /// straight to its Bibliothèque entry, see `ebookrequest://reading/<id>`).
    struct ReadingBook: Codable, Identifiable {
        let id: String
        let title: String
        let author: String
        let progress: Int
        /// Same `WidgetCoverStore` JPEG scheme as `CompletedBook.coverFilename` — `nil` on a
        /// snapshot written before this field existed, or if the download failed.
        var coverFilename: String? = nil
    }

    /// A still-pending request — just enough to list it and deep-link to it
    /// (`ebookrequest://request/<id>`, the same route a completed book already uses).
    struct PendingRequest: Codable, Identifiable {
        let id: String
        let title: String
        let author: String
        var coverFilename: String? = nil
    }

    /// A completed request the user can open right away. `coverFilename` points at a small JPEG
    /// in the App Group container (`WidgetCoverStore`) — a widget can't load remote images itself.
    struct CompletedBook: Codable, Identifiable {
        let id: String
        let title: String
        let author: String
        let coverFilename: String?
    }

    /// One row of the "Auteurs suivis" widget — mirrors `AuthorReleaseNotification`, just the
    /// slice a widget actually needs (no `message`/`createdAt`, the widget has no room to show
    /// either). No cover: `AuthorReleaseNotification` doesn't carry one.
    struct AuthorRelease: Codable, Identifiable {
        let id: String
        let title: String
        let author: String
    }

    let pendingRequestsCount: Int
    let updatedAt: Date
    /// All of these are optional/defaulted so a snapshot written by an older app version (or
    /// mid-migration, one half updated before the other — `ProfileViewModel` and
    /// `WidgetSnapshotUpdater` each only ever touch their own slice) still decodes instead of
    /// losing the whole cached snapshot over one missing field.
    var pendingRequests: [PendingRequest]? = nil
    var currentlyReadingBooks: [ReadingBook]? = nil
    /// Newest first.
    var recentCompleted: [CompletedBook]? = nil
    /// Newest first — written by `AuthorsViewModel.load()` via `WidgetSnapshotUpdater.updateAuthorReleases`.
    var recentAuthorReleases: [AuthorRelease]? = nil
}
