import Foundation

/// What the widget needs to render. Written by the main app (`ProfileViewModel`) after it loads
/// matching data, read by the widget extension's timeline provider — the only channel between
/// them, since the widget runs in its own process with no access to the app's `APIClient`/
/// `SessionManager`. Kept intentionally small: this crosses the App Group boundary via
/// `UserDefaults`, not a place for large payloads.
struct WidgetSnapshot: Codable {
    struct CurrentlyReading: Codable {
        let title: String
        let author: String
        let progress: Int
    }

    /// A completed request the user can open right away. `coverFilename` points at a small JPEG
    /// in the App Group container (`WidgetCoverStore`) — a widget can't load remote images itself.
    struct CompletedBook: Codable, Identifiable {
        let id: String
        let title: String
        let author: String
        let coverFilename: String?
    }

    let pendingRequestsCount: Int
    let currentlyReading: CurrentlyReading?
    let updatedAt: Date
    /// Newest first. Optional so a snapshot written by an older app version still decodes.
    var recentCompleted: [CompletedBook]? = nil
}
