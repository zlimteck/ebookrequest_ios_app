import Foundation
import Observation

@MainActor
@Observable
final class AddToReadingListViewModel {
    var query: String = ""
    var results: [GoogleBookResult] = []
    var isSearching = false
    var isAdding = false
    var errorMessage: String?

    private let booksSearchService: BooksSearchService
    private let readingService: ReadingService

    init(client: APIClient, initialQuery: String = "") {
        self.booksSearchService = BooksSearchService(client: client)
        self.readingService = ReadingService(client: client)
        self.query = initialQuery
    }

    func search() async {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else {
            results = []
            return
        }
        isSearching = true
        errorMessage = nil
        defer { isSearching = false }
        do {
            results = try await booksSearchService.search(query: trimmed)
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func add(_ book: GoogleBookResult) async -> Bool {
        isAdding = true
        errorMessage = nil
        defer { isAdding = false }
        do {
            try await readingService.add(
                title: book.volumeInfo.title,
                author: book.authorsText.isEmpty ? "Auteur inconnu" : book.authorsText,
                thumbnail: book.volumeInfo.imageLinks?.thumbnail,
                googleBooksId: book.id
            )
            return true
        } catch let error as APIError {
            errorMessage = error.errorDescription
            return false
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }
}
