import Foundation

struct RequestComment: Codable, Identifiable, Hashable, Sendable {
    enum Role: String, Codable, Hashable, Sendable {
        case admin
        case user
    }

    let id: String
    let author: String
    let role: Role
    let text: String
    let createdAt: Date
    let seenByUser: Bool
    let seenByAdmin: Bool

    enum CodingKeys: String, CodingKey {
        case id = "_id"
        case author, role, text, createdAt, seenByUser, seenByAdmin
    }
}

struct BookRequest: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let username: String
    let author: String
    let title: String
    let link: String
    let thumbnail: String
    let description: String
    let pageCount: Int
    let publishedDate: String
    let seriesName: String
    let seriesIndex: Double?
    let downloadLink: String
    let filePath: String
    let status: RequestStatus
    let downloadedAt: Date?
    let completedAt: Date?
    let canceledAt: Date?
    let cancelReason: String?
    let reportedAt: Date?
    let reportReason: String?
    let adminComment: String
    var userComment: String
    var comments: [RequestComment]
    var format: RequestFormat
    let category: RequestCategory
    let createdAt: Date
    let updatedAt: Date?

    enum CodingKeys: String, CodingKey {
        case id = "_id"
        case username, author, title, link, thumbnail, description, pageCount, publishedDate
        case seriesName, seriesIndex, downloadLink, filePath, status, downloadedAt, completedAt, canceledAt
        case cancelReason, reportedAt, reportReason, adminComment, userComment, comments
        case format, category, createdAt, updatedAt
    }

    /// Whether the current user can still edit the format/comment before it's processed.
    /// The server (`editUserRequest`) has allowed `completed` alongside `pending` for a while —
    /// correcting a title/author often stays useful after download (Fourtoutici/LibGen file
    /// names impose no reliable ordering, so the auto-download flow can get a book's title wrong
    /// even once it's done). This just exposes that same server-side allowance in the UI, which
    /// used to hide "Modifier" outside `pending` regardless.
    var isEditableByUser: Bool { status == .pending || status == .completed }

    var unseenCommentsCount: Int {
        comments.filter { !$0.seenByUser }.count
    }

    /// Same idea as `unseenCommentsCount`, from the admin's side of the thread.
    var unseenByAdminCommentsCount: Int {
        comments.filter { !$0.seenByAdmin }.count
    }

    /// Whether `GET /api/requests/download/:id` has something to serve for this request.
    var hasDownloadableContent: Bool {
        !downloadLink.isEmpty || !filePath.isEmpty
    }
}
