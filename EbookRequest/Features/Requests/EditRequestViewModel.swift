import Foundation
import Observation

@MainActor
@Observable
final class EditRequestViewModel {
    var title: String
    var author: String
    var format: RequestFormat
    var category: RequestCategory
    var link: String
    var description: String
    var thumbnail: String
    var pageCountText: String
    var publishedDate: String
    var userComment: String
    var isSaving = false
    var errorMessage: String?

    // Metadata-candidate picker — same idea as `RequestDetailViewModel`'s "Couverture
    // manquante" card, just triggered manually here (a "Récupérer les métadonnées" button)
    // rather than automatically for a request with no thumbnail.
    var metadataCandidates: [GoogleBookResult] = []
    var isLoadingMetadataCandidates = false
    var metadataErrorMessage: String?

    private let requestId: String
    private let originalUserComment: String
    private let service: RequestsService
    private let booksSearchService: BooksSearchService

    init(request: BookRequest, client: APIClient) {
        self.requestId = request.id
        self.title = request.title
        self.author = request.author
        self.format = request.format
        self.category = request.category == .unspecified ? .ebook : request.category
        self.link = request.link
        self.description = request.description
        self.thumbnail = request.thumbnail
        self.pageCountText = request.pageCount > 0 ? String(request.pageCount) : ""
        self.publishedDate = request.publishedDate
        self.userComment = request.userComment
        self.originalUserComment = request.userComment
        self.service = RequestsService(client: client)
        self.booksSearchService = BooksSearchService(client: client)
    }

    /// Manual search by whatever title/author is currently typed in the form — not the original
    /// request's values, so correcting a wrong title first and then fetching metadata for the
    /// *corrected* title works as expected.
    func fetchMetadataCandidates() async {
        isLoadingMetadataCandidates = true
        metadataErrorMessage = nil
        defer { isLoadingMetadataCandidates = false }
        do {
            metadataCandidates = try await booksSearchService.search(query: title, author: author)
            if metadataCandidates.isEmpty {
                metadataErrorMessage = "Aucun résultat trouvé."
            }
        } catch let error as APIError {
            metadataErrorMessage = error.errorDescription
        } catch {
            metadataErrorMessage = error.localizedDescription
        }
    }

    func applyMetadataCandidate(_ candidate: GoogleBookResult) {
        title = candidate.volumeInfo.title
        author = candidate.authorsText
        thumbnail = candidate.volumeInfo.imageLinks?.thumbnail ?? thumbnail
        description = candidate.volumeInfo.description ?? description
        if let pageCount = candidate.volumeInfo.pageCount, pageCount > 0 {
            pageCountText = "\(pageCount)"
        }
        if let publishedDate = candidate.volumeInfo.publishedDate {
            self.publishedDate = publishedDate
        }
    }

    /// Mirrors the server's `/^\d{4}(-\d{2}(-\d{2})?)?$/` check (year, or year-month, or
    /// year-month-day) without pulling in Swift's regex engine for one small field.
    var isPublishedDateValid: Bool {
        guard !publishedDate.isEmpty else { return true }
        let parts = publishedDate.split(separator: "-", omittingEmptySubsequences: false)
        guard (1...3).contains(parts.count) else { return false }
        guard parts[0].count == 4, parts[0].allSatisfy(\.isNumber) else { return false }
        for part in parts.dropFirst() {
            guard part.count == 2, part.allSatisfy(\.isNumber) else { return false }
        }
        return true
    }

    var canSave: Bool {
        !title.trimmingCharacters(in: .whitespaces).isEmpty
            && !author.trimmingCharacters(in: .whitespaces).isEmpty
            && isPublishedDateValid
    }

    func save() async -> BookRequest? {
        guard canSave else { return nil }
        isSaving = true
        errorMessage = nil
        defer { isSaving = false }
        do {
            var updated = try await service.updateRequestDetails(
                id: requestId,
                title: title,
                author: author,
                format: format,
                link: link,
                description: description,
                thumbnail: thumbnail,
                pageCount: Int(pageCountText) ?? 0,
                publishedDate: publishedDate,
                category: category
            )
            if userComment != originalUserComment {
                updated.userComment = try await service.updateUserComment(id: requestId, comment: userComment)
            }
            return updated
        } catch let error as APIError {
            errorMessage = error.errorDescription
            return nil
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }
}
