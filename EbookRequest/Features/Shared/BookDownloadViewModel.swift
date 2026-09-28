import Foundation
import Observation

@MainActor
@Observable
final class BookDownloadViewModel {
    enum State: Equatable {
        case idle
        /// `nil` progress means the server didn't send a Content-Length (indeterminate).
        case downloading(progress: Double?)
        case readyToOpen(URL)
        case failed(String)
    }

    private(set) var state: State = .idle

    private let downloader = EbookDownloader()
    private let client: APIClient
    private let requestId: String
    private let fallbackFilename: String
    private let title: String
    private let thumbnail: String

    init(requestId: String, fallbackFilename: String, title: String, thumbnail: String, client: APIClient) {
        self.requestId = requestId
        self.fallbackFilename = fallbackFilename
        self.title = title
        self.thumbnail = thumbnail
        self.client = client
        checkForExistingDownload()
    }

    /// Called from `init` (so `BookDownloadButton` can show "Ouvrir" right away on reappearing,
    /// no tap required) and safe to call again any time — e.g. after `reset()`.
    func checkForExistingDownload() {
        guard case .idle = state else { return }
        if let existing = DownloadsCache.existingFile(requestId: requestId) {
            state = .readyToOpen(existing)
            recordMetadata()
        }
    }

    /// `DownloadsCacheView` only has the cache directory's filenames to go on, so it can't show a
    /// cover/title on its own — recorded here, at the one point that actually has both.
    private func recordMetadata() {
        DownloadsCache.recordMetadata(requestId: requestId, title: title, thumbnail: thumbnail)
    }

    func start() async {
        // Someone may have tapped "Lire" before the initializer's check finished, or before
        // `reset()`'s caller re-ran it — cheap enough to just re-check here too rather than
        // trust the state is already up to date.
        checkForExistingDownload()
        guard case .idle = state else { return }

        state = .downloading(progress: nil)
        do {
            let request = try await client.authorizedRequest(APIEndpoint(path: "/api/requests/download/\(requestId)", contentType: nil))
            let result = try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<(fileURL: URL, suggestedFilename: String?), Error>) in
                downloader.start(request: request) { [weak self] progress in
                    Task { @MainActor in
                        guard let self, case .downloading = self.state else { return }
                        self.state = .downloading(progress: progress)
                    }
                } onCompletion: { result in
                    continuation.resume(with: result)
                }
            }
            let finalURL = try relocate(result.fileURL, suggestedFilename: result.suggestedFilename)
            state = .readyToOpen(finalURL)
            recordMetadata()
        } catch let error as APIError {
            state = .failed(error.errorDescription ?? "Erreur de téléchargement")
        } catch {
            state = .failed(error.localizedDescription)
        }
    }

    func cancel() {
        downloader.cancel()
        state = .idle
    }

    func reset() {
        state = .idle
    }

    /// Prefers the server's own `Content-Disposition` filename for its *extension* (the true
    /// content type, sniffed server-side from the actual file) over `fallbackFilename`'s guess —
    /// this is what was causing a comic archive with an unknown `format` to get named "*.epub"
    /// and then fail to open in the in-app reader (misidentified as EPUB by Readium's own
    /// sniffer, which leans on the extension when content alone is ambiguous). Still uses our
    /// own sanitized title as the filename's base, only borrowing the real extension.
    private func relocate(_ tempURL: URL, suggestedFilename: String?) throws -> URL {
        let ext = suggestedFilename.map { ($0 as NSString).pathExtension }.flatMap { $0.isEmpty ? nil : $0 }
        let filename = ext.map { "\((fallbackFilename as NSString).deletingPathExtension).\($0)" } ?? fallbackFilename
        let destination = DownloadsCache.directory.appendingPathComponent("\(requestId)-\(filename)")
        if FileManager.default.fileExists(atPath: destination.path) {
            try? FileManager.default.removeItem(at: destination)
        }
        // Any other file previously cached for this same request under a different guessed
        // extension is now stale (mirrors `DownloadsCache.existingFile(requestId: requestId)`'s prefix-match reasoning).
        if let stale = DownloadsCache.existingFile(requestId: requestId), stale.lastPathComponent != destination.lastPathComponent {
            try? FileManager.default.removeItem(at: stale)
        }
        try FileManager.default.moveItem(at: tempURL, to: destination)
        return destination
    }
}
