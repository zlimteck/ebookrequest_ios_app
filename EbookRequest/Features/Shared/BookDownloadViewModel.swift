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

    init(requestId: String, fallbackFilename: String, client: APIClient) {
        self.requestId = requestId
        self.fallbackFilename = fallbackFilename
        self.client = client
    }

    func start() async {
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
            let finalURL = try relocate(result.fileURL, suggestedName: result.suggestedFilename)
            state = .readyToOpen(finalURL)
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

    private func relocate(_ tempURL: URL, suggestedName: String?) throws -> URL {
        let filename = suggestedName ?? fallbackFilename
        let destination = FileManager.default.temporaryDirectory.appendingPathComponent(filename)
        if FileManager.default.fileExists(atPath: destination.path) {
            try? FileManager.default.removeItem(at: destination)
        }
        try FileManager.default.moveItem(at: tempURL, to: destination)
        return destination
    }
}
