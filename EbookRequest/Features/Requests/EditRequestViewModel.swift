import Foundation
import Observation

@MainActor
@Observable
final class EditRequestViewModel {
    var title: String
    var author: String
    var format: RequestFormat
    var link: String
    var description: String
    var thumbnail: String
    var pageCountText: String
    var publishedDate: String
    var userComment: String
    var isSaving = false
    var errorMessage: String?

    private let requestId: String
    private let originalUserComment: String
    private let service: RequestsService

    init(request: BookRequest, client: APIClient) {
        self.requestId = request.id
        self.title = request.title
        self.author = request.author
        self.format = request.format
        self.link = request.link
        self.description = request.description
        self.thumbnail = request.thumbnail
        self.pageCountText = request.pageCount > 0 ? String(request.pageCount) : ""
        self.publishedDate = request.publishedDate
        self.userComment = request.userComment
        self.originalUserComment = request.userComment
        self.service = RequestsService(client: client)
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
                publishedDate: publishedDate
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
