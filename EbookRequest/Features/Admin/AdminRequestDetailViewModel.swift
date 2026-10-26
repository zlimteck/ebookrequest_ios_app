import Foundation
import Observation

@MainActor
@Observable
final class AdminRequestDetailViewModel {
    private(set) var request: BookRequest
    var adminComment: String
    var downloadLinkDraft: String = ""
    var commentDraft: String = ""
    var isSendingComment = false
    var isUpdatingStatus = false
    var isSavingComment = false
    var isSavingLink = false
    var isUploadingFile = false
    /// 0...1, only set while a file past the chunking threshold (80 MB) is going up in pieces —
    /// `nil` for a normal single-request upload, which has no meaningful progress to show.
    var uploadProgress: Double?
    var isSelectingExistingFile = false
    var errorMessage: String?
    /// Set only by `apply(_:successMessage:)` when the operation actually succeeds — there was no
    /// confirmation at all before for file-related actions (upload, pick an existing file, save a
    /// link), which left an admin wondering whether a long chunked upload on an already-completed
    /// request had actually finished or silently failed, since nothing in the UI changed either
    /// way once the request was already `.completed`. Cleared at the start of every `apply(_:)`
    /// call so a stale success message from a previous action never lingers next to a new error.
    var successMessage: String?

    var existingFiles: [AdminUploadedFile] = []
    var isLoadingExistingFiles = false
    var existingFilesErrorMessage: String?

    var metadataCandidates: [MetadataCandidate] = []
    var isLoadingMetadataCandidates = false
    var isApplyingMetadataCandidate = false
    var metadataErrorMessage: String?

    private let service: AdminService
    private let requestsService: RequestsService

    init(request: BookRequest, client: APIClient) {
        self.request = request
        self.adminComment = request.adminComment
        self.service = AdminService(client: client)
        self.requestsService = RequestsService(client: client)
    }

    /// Same thread the requester sees in `RequestDetailView` — admins previously only had the
    /// single `adminComment` note field, with no way to read or reply to the actual conversation.
    func markCommentsSeen() async {
        guard request.unseenCommentsCount > 0 else { return }
        try? await requestsService.markCommentsSeen(id: request.id)
    }

    func sendComment() async {
        let text = commentDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        isSendingComment = true
        defer { isSendingComment = false }
        do {
            let comment = try await requestsService.addComment(id: request.id, text: text)
            request.comments.append(comment)
            commentDraft = ""
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Same endpoint as `RequestDetailViewModel` — allowed for the owner or an admin
    /// server-side (`bookRequestController.js`: `getMetadataCandidates`/`applyMetadataCandidate`).
    func loadMetadataCandidates() async {
        isLoadingMetadataCandidates = true
        metadataErrorMessage = nil
        metadataCandidates = []
        defer { isLoadingMetadataCandidates = false }
        do {
            metadataCandidates = try await requestsService.metadataCandidates(id: request.id)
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
            request = try await requestsService.applyMetadataCandidate(id: request.id, googleBooksId: candidate.googleBooksId)
            return true
        } catch let error as APIError {
            metadataErrorMessage = error.errorDescription
            return false
        } catch {
            metadataErrorMessage = error.localizedDescription
            return false
        }
    }

    func updateStatus(_ status: RequestStatus, reason: String? = nil) async {
        isUpdatingStatus = true
        defer { isUpdatingStatus = false }
        await apply { try await self.service.updateStatus(id: self.request.id, status: status, reason: reason) }
    }

    func saveComment() async {
        isSavingComment = true
        defer { isSavingComment = false }
        await apply { try await self.service.updateAdminComment(id: self.request.id, comment: self.adminComment) }
    }

    func saveDownloadLink() async {
        let trimmed = downloadLinkDraft.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        isSavingLink = true
        defer { isSavingLink = false }
        await apply(successMessage: "Lien enregistré.") { try await self.service.setDownloadLink(id: self.request.id, link: trimmed) }
        if errorMessage == nil { downloadLinkDraft = "" }
    }

    func uploadFile(filename: String, mimeType: String, data: Data) async {
        isUploadingFile = true
        uploadProgress = nil
        defer {
            isUploadingFile = false
            uploadProgress = nil
        }
        await apply(successMessage: "Fichier envoyé avec succès.") {
            try await self.service.uploadDownloadFile(
                id: self.request.id, filename: filename, mimeType: mimeType, fileData: data,
                onProgress: { [weak self] progress in
                    Task { @MainActor in self?.uploadProgress = progress }
                }
            )
        }
    }

    /// Fetched lazily — only when the "Sélectionner un fichier existant" browser is actually
    /// opened, not on every detail-screen load.
    func loadExistingFilesIfNeeded() async {
        guard existingFiles.isEmpty else { return }
        isLoadingExistingFiles = true
        existingFilesErrorMessage = nil
        defer { isLoadingExistingFiles = false }
        do {
            existingFiles = try await service.uploadsList()
        } catch let error as APIError {
            existingFilesErrorMessage = error.errorDescription
        } catch {
            existingFilesErrorMessage = error.localizedDescription
        }
    }

    func selectExistingFile(_ file: AdminUploadedFile) async {
        isSelectingExistingFile = true
        defer { isSelectingExistingFile = false }
        await apply(successMessage: "Fichier associé avec succès.") {
            try await self.service.selectExistingFile(id: self.request.id, filePath: file.filePath)
        }
    }

    /// Called after a connector search's download completes (`ConnectorsSearchView`) — there's
    /// no single-request GET endpoint, so this refetches the admin list and picks the matching
    /// one back out, same cost as the initial list load this screen was opened from.
    func refresh() async {
        guard let refreshed = try? await service.allRequests().first(where: { $0.id == request.id }) else { return }
        request = refreshed
    }

    private func apply(successMessage: String? = nil, _ operation: () async throws -> BookRequest) async {
        self.successMessage = nil
        do {
            request = try await operation()
            errorMessage = nil
            self.successMessage = successMessage
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
