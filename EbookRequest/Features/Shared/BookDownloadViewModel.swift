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

    /// Keyed by `requestId` (not the server's dynamic `suggestedFilename`, only known *after* a
    /// download completes) so a previously-downloaded file can be found again without first
    /// downloading it — `temporaryDirectory` (the old destination) is meant to be wiped by iOS
    /// at any time and was never actually checked before re-downloading, so returning to this
    /// screen always re-fetched the file over the network even when it was already on disk.
    private var destinationURL: URL {
        DownloadsCache.directory.appendingPathComponent("\(requestId)-\(fallbackFilename)")
    }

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
        if FileManager.default.fileExists(atPath: destinationURL.path) {
            state = .readyToOpen(destinationURL)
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
            let finalURL = try relocate(result.fileURL)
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

    private func relocate(_ tempURL: URL) throws -> URL {
        let destination = destinationURL
        if FileManager.default.fileExists(atPath: destination.path) {
            try? FileManager.default.removeItem(at: destination)
        }
        try FileManager.default.moveItem(at: tempURL, to: destination)
        return destination
    }
}
