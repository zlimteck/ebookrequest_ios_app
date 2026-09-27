import Foundation

/// One request linked to a stored file — enough to show "lié à N demande(s)" and, when deleting
/// a file that's still in use, list exactly which demands would revert to pending without an
/// extra round-trip.
struct LinkedRequestSummary: Decodable, Identifiable, Sendable {
    let id: String
    let title: String
    let author: String
    let username: String
    let status: RequestStatus

    enum CodingKeys: String, CodingKey {
        case id = "_id"
        case title, author, username, status
    }
}

/// `GET /api/admin/files` — the full file-manager listing (supersedes the older, narrower
/// `GET /api/admin/uploads-list` behind `AdminUploadedFile`/`AdminService.uploadsList()`, which
/// stays as-is since it backs a different, request-scoped "reuse an existing file" flow).
struct AdminManagedFile: Decodable, Identifiable, Sendable {
    let name: String
    let filePath: String
    let size: Int
    let modifiedAt: Date
    let linkedRequests: [LinkedRequestSummary]

    var id: String { filePath }
}

/// `AdminService.deleteFile(name:confirm:)`'s two possible outcomes — the server refuses a
/// non-confirmed delete of a file still linked to requests, handing back exactly which ones so
/// the confirmation dialog can list them without a second network call.
enum FileDeleteOutcome: Sendable {
    case requiresConfirmation([LinkedRequestSummary])
    case deleted(unlinkedRequests: Int)
}
