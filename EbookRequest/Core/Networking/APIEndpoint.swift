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

    static func json<Body: Encodable>(
        _ path: String,
        method: HTTPMethod,
        body: Body,
        encoder: JSONEncoder
    ) throws -> APIEndpoint {
        APIEndpoint(path: path, method: method, body: try encoder.encode(body), contentType: "application/json")
    }
}
