import Testing
import Foundation
@testable import EbookRequest_Full

/// Its own URLProtocol (and its own static handler) rather than reusing `MockURLProtocol` from
/// `APIClientTests` — Swift Testing runs tests in parallel, and two suites writing the same
/// global handler would race each other.
final class ChunkMockURLProtocol: URLProtocol {
    nonisolated(unsafe) static var handler: ((URLRequest) -> (Int, Data))?

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let handler = ChunkMockURLProtocol.handler else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }
        let (status, data) = handler(request)
        let response = HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: data)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

private final class CallLog: @unchecked Sendable {
    private let lock = NSLock()
    private var paths: [String] = []
    private var values: [Double] = []

    func record(_ path: String) { lock.withLock { paths.append(path) } }
    func count(of path: String) -> Int { lock.withLock { paths.filter { $0 == path }.count } }
    func recordProgress(_ value: Double) { lock.withLock { values.append(value) } }
    var progress: [Double] { lock.withLock { values } }
}

/// Serialized: the handler above is process-global state.
@Suite(.serialized)
struct ChunkedUploadTests {
    private let initPath = "/api/admin/chunked-upload/init"
    private let chunkPath = "/api/admin/chunked-upload/chunk"
    private let finalizePath = "/api/admin/chunked-upload/finalize"
    private let abortPath = "/api/admin/chunked-upload/abort"

    private func makeService() async -> AdminService {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [ChunkMockURLProtocol.self]
        let client = APIClient(session: URLSession(configuration: configuration))
        await client.configure(baseURL: URL(string: "https://example.test")!, accessToken: "t")
        return AdminService(client: client, chunkRetryDelay: 0)
    }

    private func json(_ text: String) -> Data { text.data(using: .utf8)! }

    @Test func aTransientChunkFailureIsRetriedAndTheUploadCompletes() async throws {
        let log = CallLog()
        ChunkMockURLProtocol.handler = { [self] request in
            let path = request.url?.path ?? ""
            log.record(path)
            switch path {
            case initPath: return (200, json(#"{"uploadId":"u1"}"#))
            case chunkPath:
                // First attempt fails with a 503, the retry goes through.
                return log.count(of: chunkPath) == 1 ? (503, json(#"{"error":"indisponible"}"#)) : (200, json(#"{"success":true}"#))
            case finalizePath: return (200, json(#"{"success":true,"filename":"livre-1.epub","filePath":"books/livre-1.epub"}"#))
            default: return (200, json(#"{"success":true}"#))
            }
        }

        let result = try await makeService().uploadChunked(filename: "livre.epub", mimeType: "application/epub+zip", fileData: Data(count: 1024))

        #expect(result.filePath == "books/livre-1.epub")
        #expect(log.count(of: chunkPath) == 2)
        #expect(log.count(of: abortPath) == 0)
    }

    @Test func aClientErrorIsNotRetriedAndAbortsTheUpload() async throws {
        let log = CallLog()
        ChunkMockURLProtocol.handler = { [self] request in
            let path = request.url?.path ?? ""
            log.record(path)
            switch path {
            case initPath: return (200, json(#"{"uploadId":"u1"}"#))
            case chunkPath: return (400, json(#"{"error":"Upload inconnu ou expiré."}"#))
            default: return (200, json(#"{"success":true}"#))
            }
        }

        await #expect(throws: APIError.self) {
            try await makeService().uploadChunked(filename: "livre.epub", mimeType: "application/epub+zip", fileData: Data(count: 1024))
        }

        #expect(log.count(of: chunkPath) == 1)
        #expect(log.count(of: abortPath) == 1)
        #expect(log.count(of: finalizePath) == 0)
    }

    @Test func givesUpAfterThreeTransientFailuresOfTheSameChunk() async throws {
        let log = CallLog()
        ChunkMockURLProtocol.handler = { [self] request in
            let path = request.url?.path ?? ""
            log.record(path)
            switch path {
            case initPath: return (200, json(#"{"uploadId":"u1"}"#))
            case chunkPath: return (502, json(#"{"error":"bad gateway"}"#))
            default: return (200, json(#"{"success":true}"#))
            }
        }

        await #expect(throws: APIError.self) {
            try await makeService().uploadChunked(filename: "livre.epub", mimeType: "application/epub+zip", fileData: Data(count: 1024))
        }

        #expect(log.count(of: chunkPath) == 3)
        #expect(log.count(of: abortPath) == 1)
    }

    @Test func aFileOverTwoChunkSizesIsSplitInThreeWithProgressReachingOne() async throws {
        let log = CallLog()
        ChunkMockURLProtocol.handler = { [self] request in
            let path = request.url?.path ?? ""
            log.record(path)
            switch path {
            case initPath: return (200, json(#"{"uploadId":"u1"}"#))
            case finalizePath: return (200, json(#"{"success":true,"filename":"gros.cbz","filePath":"books/gros.cbz"}"#))
            default: return (200, json(#"{"success":true}"#))
            }
        }

        // 41 MB with 20 MB chunks: two full chunks and a 1 MB remainder.
        let data = Data(count: 41 * 1024 * 1024)
        let result = try await makeService().uploadChunked(
            filename: "gros.cbz", mimeType: "application/octet-stream", fileData: data,
            onProgress: { log.recordProgress($0) }
        )

        #expect(result.filename == "gros.cbz")
        #expect(log.count(of: chunkPath) == 3)
        #expect(log.progress.count == 3)
        #expect(log.progress.last == 1.0)
    }
}
