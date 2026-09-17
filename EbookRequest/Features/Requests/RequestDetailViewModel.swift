import Foundation
import Observation

@MainActor
@Observable
final class RequestDetailViewModel {
    private(set) var request: BookRequest
    var commentDraft: String = ""
    var isSending = false
    var errorMessage: String?

    var metadataCandidates: [MetadataCandidate] = []
    var isLoadingMetadataCandidates = false
    var isApplyingMetadataCandidate = false
    var metadataErrorMessage: String?

    private let service: RequestsService

    init(request: BookRequest, client: APIClient) {
        self.request = request
        self.service = RequestsService(client: client)
    }

    func loadMetadataCandidates() async {
        isLoadingMetadataCandidates = true
        metadataErrorMessage = nil
        metadataCandidates = []
        defer { isLoadingMetadataCandidates = false }
        do {
            metadataCandidates = try await service.metadataCandidates(id: request.id)
        } catch let error as APIError {
            metadataErrorMessage = error.errorDescription
        } catch {
            metadataErrorMessage = error.localizedDescription
        }
    }

    func applyMetadataCandidate(_ candidate: MetadataCandidate) async -> Bool {
        isApplyingMetadataCandidate = true
        metadataErrorMessage = nil
        defer { isApplyingMetadataCandidate = false }
        do {
            request = try await service.applyMetadataCandidate(id: request.id, googleBooksId: candidate.googleBooksId)
            return true
        } catch let error as APIError {
            metadataErrorMessage = error.errorDescription
            return false
        } catch {
            metadataErrorMessage = error.localizedDescription
            return false
        }
    }

    func markCommentsSeen() async {
        guard request.unseenCommentsCount > 0 else { return }
        try? await service.markCommentsSeen(id: request.id)
    }

    func sendComment() async {
        let text = commentDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        isSending = true
        defer { isSending = false }
        do {
            let comment = try await service.addComment(id: request.id, text: text)
            request.comments.append(comment)
            commentDraft = ""
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func applyEdit(_ updated: BookRequest) {
        let titleOrAuthorChanged = request.title != updated.title || request.author != updated.author
        request = updated
        // A cached cover suggestion was searched under the old title/author — stale once either
        // changes, so drop it and, if still relevant (no cover yet), search again right away
        // rather than leaving a suggestion for the wrong book until the next screen visit.
        if titleOrAuthorChanged {
            metadataCandidates = []
            Task {
                await MetadataSearchCache.requestMetadataCandidates.invalidate(updated.id)
                if updated.thumbnail.isEmpty {
                    await loadMetadataCandidates()
                }
            }
        }
    }

    func delete() async -> Bool {
        do {
            try await service.delete(id: request.id)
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
