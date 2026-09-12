import Foundation
import Observation

@MainActor
@Observable
final class ReadingLibraryDetailViewModel {
    private(set) var entry: ReadingEntry
    var rating: Int
    var readingProgress: Int
    var notes: String
    var errorMessage: String?

    var metadataCandidates: [GoogleBookResult] = []
    var isLoadingMetadataCandidates = false
    var isApplyingMetadataCandidate = false
    var metadataErrorMessage: String?

    private let service: ReadingService
    private let booksSearchService: BooksSearchService
    private var notesCommitTask: Task<Void, Never>?

    init(entry: ReadingEntry, client: APIClient) {
        self.entry = entry
        self.rating = entry.rating
        self.readingProgress = entry.readingProgress
        self.notes = entry.notes
        self.service = ReadingService(client: client)
        self.booksSearchService = BooksSearchService(client: client)
    }

    /// No dedicated `metadata-candidates` endpoint exists for reading-list entries (unlike
    /// requests) — reuses the plain Google Books search instead.
    func loadMetadataCandidates() async {
        isLoadingMetadataCandidates = true
        metadataErrorMessage = nil
        metadataCandidates = []
        defer { isLoadingMetadataCandidates = false }
        do {
            metadataCandidates = try await booksSearchService.search(query: entry.title, author: entry.author)
        } catch let error as APIError {
            metadataErrorMessage = error.errorDescription
        } catch {
            metadataErrorMessage = error.localizedDescription
        }
    }

    func applyMetadataCandidate(_ candidate: GoogleBookResult) async -> Bool {
        guard let thumbnail = candidate.volumeInfo.imageLinks?.thumbnail else { return false }
        isApplyingMetadataCandidate = true
        metadataErrorMessage = nil
        defer { isApplyingMetadataCandidate = false }
        do {
            entry = try await service.update(id: entry.id, thumbnail: thumbnail).mergingLinkedRequest(from: entry)
            return true
        } catch let error as APIError {
            metadataErrorMessage = error.errorDescription
            return false
        } catch {
            metadataErrorMessage = error.localizedDescription
            return false
        }
    }

    func updateStatus(_ status: ReadingStatus) async {
        await apply { try await self.service.update(id: self.entry.id, status: status) }
    }

    func commitProgress() async {
        await apply { try await self.service.update(id: self.entry.id, readingProgress: self.readingProgress) }
    }

    func commitRating() async {
        await apply { try await self.service.update(id: self.entry.id, rating: self.rating) }
    }

    /// Debounces notes updates so we don't fire a network request on every keystroke.
    func scheduleNotesCommit() {
        notesCommitTask?.cancel()
        notesCommitTask = Task {
            try? await Task.sleep(for: .milliseconds(600))
            guard !Task.isCancelled else { return }
            await apply { try await self.service.update(id: self.entry.id, notes: self.notes) }
        }
    }

    func delete() async -> Bool {
        do {
            try await service.delete(id: entry.id)
            return true
        } catch let error as APIError {
            errorMessage = error.errorDescription
            return false
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    private func apply(_ operation: () async throws -> ReadingEntry) async {
        do {
            entry = try await operation().mergingLinkedRequest(from: entry)
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
