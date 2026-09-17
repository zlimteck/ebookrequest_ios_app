import Foundation

struct BooksSearchService {
    let client: APIClient

    /// Cached for the app's lifetime (see `MetadataSearchCache`) — every request/reading detail
    /// screen calls this with the same title/author on each appearance, and the result never
    /// changes within a session.
    func search(query: String, author: String? = nil) async throws -> [GoogleBookResult] {
        let cacheKey = "\(query.lowercased())|\(author?.lowercased() ?? "")"
        if let cached = await MetadataSearchCache.googleBooksSearch.value(for: cacheKey) {
            return cached
        }
        var queryItems: [URLQueryItem] = [URLQueryItem(name: "q", value: query)]
        if let author, !author.isEmpty {
            queryItems.append(URLQueryItem(name: "author", value: author))
        }
        let response: GoogleBooksSearchResponse = try await client.send(
            APIEndpoint(path: "/api/books/search", queryItems: queryItems)
        )
        await MetadataSearchCache.googleBooksSearch.store(response.results, for: cacheKey)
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
