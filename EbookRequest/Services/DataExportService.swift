import Foundation

/// Downloads the account's data exports (`GET /api/users/me/export`, JSON, and
/// `GET /api/reading/export`, CSV) into a temporary file the share sheet can hand off.
struct DataExportService {
    enum Kind {
        case accountJSON
        case readingLibraryCSV

        var path: String {
            switch self {
            case .accountJSON: return "/api/users/me/export"
            case .readingLibraryCSV: return "/api/reading/export"
            }
        }

        var fallbackFilename: String {
            switch self {
            case .accountJSON: return "ebookrequest-export.json"
            case .readingLibraryCSV: return "ebookrequest-bibliotheque.csv"
            }
        }
    }

    let client: APIClient

    func export(_ kind: Kind) async throws -> URL {
        let request = try await client.authorizedRequest(APIEndpoint(path: kind.path, contentType: nil))
        let downloader = EbookDownloader()
        let result = try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<(fileURL: URL, suggestedFilename: String?), Error>) in
            downloader.start(request: request) { _ in } onCompletion: { result in
                continuation.resume(with: result)
            }
        }
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("Exports", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let destination = directory.appendingPathComponent(result.suggestedFilename ?? kind.fallbackFilename)
        try? FileManager.default.removeItem(at: destination)
        try FileManager.default.moveItem(at: result.fileURL, to: destination)
        return destination
    }
}
