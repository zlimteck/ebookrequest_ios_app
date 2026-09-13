import Foundation

// `ISO8601DateFormatter` isn't marked `Sendable`, but it's only ever read from here
// (`.date(from:)`, never reconfigured after setup) — safe to share across the decoder's
// `@Sendable` closure below despite the compiler not knowing that on its own.
private nonisolated(unsafe) let fractionalISO8601Formatter: ISO8601DateFormatter = {
    let formatter = ISO8601DateFormatter()
    formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    return formatter
}()

private nonisolated(unsafe) let plainISO8601Formatter: ISO8601DateFormatter = {
    let formatter = ISO8601DateFormatter()
    formatter.formatOptions = [.withInternetDateTime]
    return formatter
}()

actor APIClient {
    private var baseURL: URL?
    private var accessToken: String?
    private let session: URLSession
    private let decoder: JSONDecoder
    private let encoder: JSONEncoder

    /// Notified once per 401 response so the session layer can react (e.g. sign the user out).
    /// Set by `SessionManager`; kept `Sendable` since it's invoked from actor context.
    private var onUnauthorized: (@Sendable () -> Void)?

    init(session: URLSession = .shared) {
        self.session = session

        let decoder = JSONDecoder()
        // The server (Node/MongoDB) serializes dates with milliseconds
        // ("2024-01-15T10:30:00.123Z"), which the plain `.iso8601` strategy can't parse —
        // it silently fails the whole response's decode. Try fractional seconds first,
        // then fall back to the no-fraction form some fields may still use.
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let string = try container.decode(String.self)
            if let date = fractionalISO8601Formatter.date(from: string) { return date }
            if let date = plainISO8601Formatter.date(from: string) { return date }
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Invalid ISO8601 date: \(string)")
        }
        self.decoder = decoder

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        self.encoder = encoder
    }

    func configure(baseURL: URL, accessToken: String) {
        self.baseURL = baseURL
        self.accessToken = accessToken
    }

    func clearConfiguration() {
        baseURL = nil
        accessToken = nil
    }

    func setUnauthorizedHandler(_ handler: @escaping @Sendable () -> Void) {
        onUnauthorized = handler
    }

    var isConfigured: Bool {
        baseURL != nil && accessToken != nil
    }

    var configuredServerURL: URL? { baseURL }

    var jsonEncoder: JSONEncoder { encoder }

    /// Builds an authorized `URLRequest` for callers that need to drive the request themselves
    /// (e.g. a `URLSessionDownloadDelegate`-based downloader for progress/cancellation, which
    /// can't go through `send` since it needs to run outside the actor).
    func authorizedRequest(_ endpoint: APIEndpoint) throws -> URLRequest {
        try makeRequest(for: endpoint)
    }

    /// Sends a request and decodes the JSON response body as `T`.
    @discardableResult
    func send<T: Decodable>(_ endpoint: APIEndpoint) async throws -> T {
        let data = try await sendRawData(endpoint)
        do {
            return try decoder.decode(T.self, from: data)
        } catch {
            throw APIError.decoding(String(describing: error))
        }
    }

    /// Sends a request and discards the response body (still validates the status code).
    func send(_ endpoint: APIEndpoint) async throws {
        _ = try await sendRawData(endpoint)
    }

    private func sendRawData(_ endpoint: APIEndpoint) async throws -> Data {
        let request = try makeRequest(for: endpoint)

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw APIError.network(error.localizedDescription)
        }

        guard let httpResponse = response as? HTTPURLResponse else {
            throw APIError.invalidResponse
        }

        try validate(status: httpResponse.statusCode, data: data)
        return data
    }

    private func validate(status: Int, data: Data) throws {
        guard (200...299).contains(status) else {
            if status == 401 {
                onUnauthorized?()
                throw APIError.unauthorized
            }
            throw APIError.server(status: status, message: extractErrorMessage(from: data))
        }
    }

    private func extractErrorMessage(from data: Data) -> String {
        struct ServerError: Decodable { let error: String? }
        if let decoded = try? JSONDecoder().decode(ServerError.self, from: data), let message = decoded.error {
            return message
        }
        return "Erreur serveur"
    }

    private func makeRequest(for endpoint: APIEndpoint) throws -> URLRequest {
        guard let baseURL, let accessToken else {
            throw APIError.notConfigured
        }
        guard var components = URLComponents(url: baseURL.appendingPathComponent(endpoint.path), resolvingAgainstBaseURL: false) else {
            throw APIError.invalidURL
        }
        if !endpoint.queryItems.isEmpty {
            components.queryItems = endpoint.queryItems
        }
        guard let url = components.url else {
            throw APIError.invalidURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = endpoint.method.rawValue
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.setValue(appUserAgent, forHTTPHeaderField: "User-Agent")
        if let contentType = endpoint.contentType {
            request.setValue(contentType, forHTTPHeaderField: "Content-Type")
        }
        request.httpBody = endpoint.body
        return request
    }
}
