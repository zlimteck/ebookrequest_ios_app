import Testing
import Foundation
@testable import EbookRequest_Full

/// Routes every request through a stub handler instead of hitting the network.
final class MockURLProtocol: URLProtocol {
    nonisolated(unsafe) static var handler: ((URLRequest) -> (Int, Data))?

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let handler = MockURLProtocol.handler else {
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

struct APIClientTests {
    private func makeClient() -> APIClient {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [MockURLProtocol.self]
        return APIClient(session: URLSession(configuration: configuration))
    }

    @Test func sendsBearerTokenAndDecodesJSON() async throws {
        struct Payload: Decodable, Equatable { let value: Int }
        var capturedAuthHeader: String?

        MockURLProtocol.handler = { request in
            capturedAuthHeader = request.value(forHTTPHeaderField: "Authorization")
            return (200, #"{"value": 42}"#.data(using: .utf8)!)
        }

        let client = makeClient()
        await client.configure(baseURL: URL(string: "https://example.test")!, accessToken: "secret-token")
        let result: Payload = try await client.send(APIEndpoint(path: "/api/ping"))

        #expect(result == Payload(value: 42))
        #expect(capturedAuthHeader == "Bearer secret-token")
    }

    @Test func perEndpointTimeoutOverridesTheSessionDefault() async throws {
        struct Ack: Decodable { let success: Bool }
        var capturedTimeouts: [TimeInterval] = []
        MockURLProtocol.handler = { request in
            capturedTimeouts.append(request.timeoutInterval)
            return (200, #"{"success": true}"#.data(using: .utf8)!)
        }

        let client = makeClient()
        await client.configure(baseURL: URL(string: "https://example.test")!, accessToken: "t")
        let _: Ack = try await client.send(APIEndpoint(path: "/api/slow", method: .post, timeout: 180))
        let _: Ack = try await client.send(APIEndpoint(path: "/api/fast"))

        #expect(capturedTimeouts.first == 180)
        // No override: URLSession's own default (60 s), untouched.
        #expect(capturedTimeouts.last == 60)
    }

    @Test func throwsNotConfiguredWithoutCredentials() async {
        let client = makeClient()
        await #expect(throws: APIError.notConfigured) {
            let _: EmptyDecodable = try await client.send(APIEndpoint(path: "/api/ping"))
        }
    }

    @Test func unauthorizedResponseInvokesHandlerAndThrows() async {
        MockURLProtocol.handler = { _ in (401, Data()) }
        let client = makeClient()
        await client.configure(baseURL: URL(string: "https://example.test")!, accessToken: "expired")

        let flag = HandlerFlag()
        await client.setUnauthorizedHandler { flag.markCalled() }

        await #expect(throws: APIError.unauthorized) {
            try await client.send(APIEndpoint(path: "/api/requests/my-requests"))
        }
        #expect(flag.wasCalled)
    }

    @Test func serverErrorSurfacesMessageFromBody() async {
        MockURLProtocol.handler = { _ in (400, #"{"error": "Les champs auteur et titre sont obligatoires."}"#.data(using: .utf8)!) }
        let client = makeClient()
        await client.configure(baseURL: URL(string: "https://example.test")!, accessToken: "token")

        await #expect(throws: APIError.server(status: 400, message: "Les champs auteur et titre sont obligatoires.")) {
            try await client.send(APIEndpoint(path: "/api/requests", method: .post))
        }
    }
}

private struct EmptyDecodable: Decodable {}

/// Simple thread-safe box used to observe whether the unauthorized callback fired.
private final class HandlerFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var _wasCalled = false

    var wasCalled: Bool {
        lock.withLock { _wasCalled }
    }

    func markCalled() {
        lock.withLock { _wasCalled = true }
    }
}
