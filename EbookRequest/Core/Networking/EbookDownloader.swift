import Foundation

/// Downloads a book file with byte-level progress and cancellation support.
/// Needs the delegate-based `URLSessionDownloadTask` API (not `APIClient`'s actor-bound
/// `send`) since progress/cancellation must be observable while the download is in flight.
/// Not `@MainActor`-isolated on purpose: `URLSession` invokes its delegate off the main thread,
/// so callers hop to `@MainActor` themselves inside the closures they pass in.
final class EbookDownloader: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {
    typealias ProgressHandler = @Sendable (Double?) -> Void
    typealias CompletionHandler = @Sendable (Result<(fileURL: URL, suggestedFilename: String?), Error>) -> Void

    private let lock = NSLock()
    private var onProgress: ProgressHandler?
    private var onCompletion: CompletionHandler?
    private var session: URLSession?
    private var task: URLSessionDownloadTask?
    private var didComplete = false

    func start(request: URLRequest, onProgress: @escaping ProgressHandler, onCompletion: @escaping CompletionHandler) {
        lock.lock()
        self.onProgress = onProgress
        self.onCompletion = onCompletion
        didComplete = false
        lock.unlock()

        let session = URLSession(configuration: .ephemeral, delegate: self, delegateQueue: nil)
        self.session = session
        let task = session.downloadTask(with: request)
        self.task = task
        task.resume()
    }

    func cancel() {
        task?.cancel()
    }

    func urlSession(
        _ session: URLSession, downloadTask: URLSessionDownloadTask,
        didWriteData bytesWritten: Int64, totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64
    ) {
        let progress: Double? = totalBytesExpectedToWrite > 0
            ? Double(totalBytesWritten) / Double(totalBytesExpectedToWrite)
            : nil
        lock.lock()
        let handler = onProgress
        lock.unlock()
        handler?(progress)
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        lock.lock()
        defer { lock.unlock() }
        guard !didComplete else { return }

        let httpResponse = downloadTask.response as? HTTPURLResponse
        let status = httpResponse?.statusCode ?? 0

        guard (200...299).contains(status) else {
            let bodyData = try? Data(contentsOf: location)
            let message = bodyData
                .flatMap { try? JSONDecoder().decode(ServerErrorBody.self, from: $0) }?.error
                ?? "Erreur serveur (\(status))"
            didComplete = true
            onCompletion?(.failure(APIError.server(status: status, message: message)))
            return
        }

        // `location` is a temp file the system deletes right after this method returns,
        // so it must be moved synchronously before returning.
        let destination = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        do {
            try FileManager.default.moveItem(at: location, to: destination)
            didComplete = true
            onCompletion?(.success((destination, httpResponse?.suggestedFilenameFromContentDisposition)))
        } catch {
            didComplete = true
            onCompletion?(.failure(error))
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        lock.lock()
        defer { lock.unlock() }
        guard !didComplete, let error, (error as NSError).code != NSURLErrorCancelled else { return }
        didComplete = true
        onCompletion?(.failure(error))
    }
}

private struct ServerErrorBody: Decodable {
    let error: String?
}

private extension HTTPURLResponse {
    var suggestedFilenameFromContentDisposition: String? {
        guard let disposition = value(forHTTPHeaderField: "Content-Disposition") else { return nil }

        if let range = disposition.range(of: "filename\\*=UTF-8''([^;]+)", options: .regularExpression) {
            let raw = disposition[range].replacingOccurrences(of: "filename*=UTF-8''", with: "")
            return raw.removingPercentEncoding
        }
        if let range = disposition.range(of: "filename=\"?([^\";]+)\"?", options: .regularExpression) {
            let raw = disposition[range].replacingOccurrences(of: "filename=", with: "")
            return raw.trimmingCharacters(in: CharacterSet(charactersIn: "\""))
        }
        return nil
    }
}
