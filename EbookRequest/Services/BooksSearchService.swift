import Foundation

struct BooksSearchService {
    let client: APIClient

    func search(query: String, author: String? = nil) async throws -> [GoogleBookResult] {
        var queryItems: [URLQueryItem] = [URLQueryItem(name: "q", value: query)]
        if let author, !author.isEmpty {
            queryItems.append(URLQueryItem(name: "author", value: author))
        }
        let response: GoogleBooksSearchResponse = try await client.send(
            APIEndpoint(path: "/api/books/search", queryItems: queryItems)
        )
        return response.results
    }

    /// Browses an author's whole bibliography rather than searching by title — the server
    /// distinguishes this mode purely by `q` being absent while `author` is present
    /// (`authorOnly` in `googleBooks.js`), so this just omits `q` entirely.
    func searchByAuthor(_ author: String, limit: Int = 40, offset: Int = 0) async throws -> [GoogleBookResult] {
        let queryItems = [
            URLQueryItem(name: "author", value: author),
            URLQueryItem(name: "maxResults", value: String(limit)),
            URLQueryItem(name: "startIndex", value: String(offset)),
        ]
        let response: GoogleBooksSearchResponse = try await client.send(
            APIEndpoint(path: "/api/books/search", queryItems: queryItems)
        )
        return response.results
    }
}
