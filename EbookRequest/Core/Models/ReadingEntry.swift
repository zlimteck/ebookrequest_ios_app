import Foundation

/// The server only supports two states (`unread` / `read`) — despite the three-column
/// "à lire / en cours / lu" workflow sometimes described in docs, `ReadingList.js` has no
/// "in progress" status. `readingProgress` (0-100) is the closest equivalent for that idea.
enum ReadingStatus: String, Codable, CaseIterable, Identifiable, Hashable, Sendable {
    case unread
    case read

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .unread: return "Non lus"
        case .read: return "Lus"
        }
    }
}

enum ReadingSource: String, Codable, Hashable, Sendable {
    case manual
    case request
}

/// The book request behind an entry added automatically from a completed request.
/// Populated (with `status`/`downloadLink`/`filePath`) on `GET /api/reading`; on `POST`/`PUT`
/// responses it's only ever a plain id (or absent), so those fields are optional.
struct LinkedRequest: Codable, Hashable, Sendable {
    let id: String
    let status: RequestStatus?
    let downloadLink: String?
    let filePath: String?

    enum CodingKeys: String, CodingKey {
        case id = "_id"
        case status, downloadLink, filePath
    }

    /// Whether `GET /api/requests/download/:id` has something to serve for this request.
    var hasDownloadableContent: Bool {
        !(downloadLink?.isEmpty ?? true) || !(filePath?.isEmpty ?? true)
    }
}

struct ReadingEntry: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let author: String
    let thumbnail: String
    let googleBooksId: String
    var status: ReadingStatus
    let source: ReadingSource
    var linkedRequest: LinkedRequest?
    var readAt: Date?
    let rating: Int
    let epubLocation: String
    let readingProgress: Int
    let notes: String
    let createdAt: Date
    let updatedAt: Date?

    enum CodingKeys: String, CodingKey {
        case id = "_id"
        case title, author, thumbnail, googleBooksId, status, source, requestId
        case readAt, rating, epubLocation, readingProgress, notes, createdAt, updatedAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        title = try container.decode(String.self, forKey: .title)
        author = try container.decode(String.self, forKey: .author)
        thumbnail = try container.decodeIfPresent(String.self, forKey: .thumbnail) ?? ""
        googleBooksId = try container.decodeIfPresent(String.self, forKey: .googleBooksId) ?? ""
        status = try container.decode(ReadingStatus.self, forKey: .status)
        source = try container.decodeIfPresent(ReadingSource.self, forKey: .source) ?? .manual
        readAt = try container.decodeIfPresent(Date.self, forKey: .readAt)
        rating = try container.decodeIfPresent(Int.self, forKey: .rating) ?? 0
        epubLocation = try container.decodeIfPresent(String.self, forKey: .epubLocation) ?? ""
        readingProgress = try container.decodeIfPresent(Int.self, forKey: .readingProgress) ?? 0
        notes = try container.decodeIfPresent(String.self, forKey: .notes) ?? ""
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        updatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt)

        if let plainId = try? container.decodeIfPresent(String.self, forKey: .requestId) {
            linkedRequest = LinkedRequest(id: plainId, status: nil, downloadLink: nil, filePath: nil)
        } else if let populated = try? container.decodeIfPresent(LinkedRequest.self, forKey: .requestId) {
            linkedRequest = populated
        } else {
            linkedRequest = nil
        }
    }

    /// Hand-written because `linkedRequest`'s property name doesn't match its `CodingKeys` case
    /// (`requestId`, kept for decoding server responses) — synthesis can't bridge that gap on
    /// its own. Only used for `OfflineCache`'s own disk round-trip, never sent to the server.
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(title, forKey: .title)
        try container.encode(author, forKey: .author)
        try container.encode(thumbnail, forKey: .thumbnail)
        try container.encode(googleBooksId, forKey: .googleBooksId)
        try container.encode(status, forKey: .status)
        try container.encode(source, forKey: .source)
        try container.encodeIfPresent(readAt, forKey: .readAt)
        try container.encode(rating, forKey: .rating)
        try container.encode(epubLocation, forKey: .epubLocation)
        try container.encode(readingProgress, forKey: .readingProgress)
        try container.encode(notes, forKey: .notes)
        try container.encode(createdAt, forKey: .createdAt)
        try container.encodeIfPresent(updatedAt, forKey: .updatedAt)
        try container.encodeIfPresent(linkedRequest, forKey: .requestId)
    }

    /// `PUT`/`POST` responses don't repopulate `linkedRequest` — carry forward what we already
    /// know locally so the "read" affordance doesn't disappear after an unrelated update
    /// (rating, notes, status toggle...).
    func mergingLinkedRequest(from previous: ReadingEntry?) -> ReadingEntry {
        guard linkedRequest?.hasDownloadableContent != true,
              let previous, previous.id == id, previous.linkedRequest?.hasDownloadableContent == true else {
            return self
        }
        var copy = self
        copy.linkedRequest = previous.linkedRequest
        return copy
    }

    /// Applied immediately, before the server confirms — "Marquer comme lu" waiting on a full
    /// round-trip before the button's own label changes read as unresponsive/laggy. The real
    /// server response (with its own `readAt`) still overwrites this once it lands.
    func withOptimisticStatus(_ newStatus: ReadingStatus) -> ReadingEntry {
        var copy = self
        copy.status = newStatus
        copy.readAt = newStatus == .read ? Date() : nil
        return copy
    }
}
