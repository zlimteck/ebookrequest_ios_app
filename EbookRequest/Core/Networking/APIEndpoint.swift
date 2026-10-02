import Foundation

enum HTTPMethod: String {
    case get = "GET"
    case post = "POST"
    case put = "PUT"
    case patch = "PATCH"
    case delete = "DELETE"
}

struct APIEndpoint {
    var path: String
    var method: HTTPMethod = .get
    var queryItems: [URLQueryItem] = []
    var body: Data?
    var contentType: String? = "application/json"
    /// Overrides `URLSession`'s 60 s default for a request the server may legitimately sit on for
    /// longer (e.g. Calibre-Web shelf pushes, which now wait up to ~1 min for the book to be
    /// ingested before deciding on a re-upload). `nil` keeps the default.
    var timeout: TimeInterval?

    static func json<Body: Encodable>(
        _ path: String,
        method: HTTPMethod,
        body: Body,
        encoder: JSONEncoder,
        timeout: TimeInterval? = nil
    ) throws -> APIEndpoint {
        APIEndpoint(path: path, method: method, body: try encoder.encode(body), contentType: "application/json", timeout: timeout)
    }
}
