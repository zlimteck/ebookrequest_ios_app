import Foundation

/// One entry of `GET /api/admin/uploads-list` — a file already sitting in the server's
/// `uploads/books` folder, reusable for a request without re-uploading (e.g. it was uploaded
/// for a different, since-deleted or duplicate request).
struct AdminUploadedFile: Decodable, Identifiable, Sendable {
    let name: String
    /// Relative path to send back via `existingFilePath` (e.g. `"books/foo.epub"`).
    let filePath: String
    let size: Int
    let modifiedAt: Date

    var id: String { filePath }
}
