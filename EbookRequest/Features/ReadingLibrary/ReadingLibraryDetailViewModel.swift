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

    /// Purely decorative (résumé, pages, catégorie...) — unlike `metadataCandidates`, never
    /// drives an action, so failures stay silent rather than surfacing an error banner.
    private(set) var enrichedVolumeInfo: GoogleBookResult.VolumeInfo?

    private let service: ReadingService
    private let booksSearchService: BooksSearchService
    private let requestsService: RequestsService
    private var notesCommitTask: Task<Void, Never>?
    /// Bumped on every `updateStatus` call — a stale in-flight request (tapped over by a faster
    /// second one, e.g. lu→non lu→lu in quick succession) checks this before applying its
    /// response, so an out-of-order server reply can't clobber a more recent tap's result.
    private var statusRequestGeneration = 0

    init(entry: ReadingEntry, client: APIClient) {
        self.entry = entry
        self.rating = entry.rating
        self.readingProgress = entry.readingProgress
        self.notes = entry.notes
        self.service = ReadingService(client: client)
        self.booksSearchService = BooksSearchService(client: client)
        self.requestsService = RequestsService(client: client)
    }

    /// No dedicated `metadata-candidates` endpoint exists for reading-list entries (unlike
    /// requests) — reuses the plain Google Books search instead.
    func loadMetadataCandidates() async {
        isLoadingMetadataCandidates = true
        metadataErrorMessage = nil
        metadataCandidates = []
        defer { isLoadingMetadataCandidates = false }
        do {
            // A request-backed entry can use the server's own candidate search for that request
            // (several title/author-order variants, cleaned titles) — far more forgiving than a
            // plain title/author search, which is all a manually-added entry can fall back to.
            if let requestId = entry.linkedRequest?.id,
               let requestCandidates = try? await requestsService.metadataCandidates(id: requestId), !requestCandidates.isEmpty {
                metadataCandidates = requestCandidates.map(Self.googleBookResult(from:))
            } else {
                metadataCandidates = try await booksSearchService.search(query: entry.title, author: entry.author)
            }
        } catch let error as APIError {
            metadataErrorMessage = error.errorDescription
        } catch {
            metadataErrorMessage = error.localizedDescription
        }
    }

    /// No endpoint returns a single volume by id, so this re-runs the title/author search —
    /// same approach (and same best-effort accuracy) as the existing missing-cover suggestion
    /// below. `entry.googleBooksId` is unset for the vast majority of entries (auto-added from
    /// a completed request, which never records it server-side), so this can't require an exact
    /// id match; when the id IS set, prefer the matching result, otherwise fall back to the
    /// top search hit like the cover flow already does.
    func loadEnrichedMetadataIfNeeded() async {
        guard enrichedVolumeInfo == nil else { return }
        guard let results = try? await booksSearchService.search(query: entry.title, author: entry.author),
              !results.isEmpty else { return }
        if !entry.googleBooksId.isEmpty {
            enrichedVolumeInfo = results.first { $0.id == entry.googleBooksId }?.volumeInfo ?? results.first?.volumeInfo
        } else {
            enrichedVolumeInfo = results.first?.volumeInfo
        }
    }

    private static func googleBookResult(from candidate: MetadataCandidate) -> GoogleBookResult {
        GoogleBookResult(
            id: candidate.googleBooksId,
            volumeInfo: .init(
                title: candidate.title,
                authors: candidate.authors.isEmpty ? nil : [candidate.authors],
                publishedDate: candidate.publishedDate,
                description: candidate.description.isEmpty ? nil : candidate.description,
                pageCount: candidate.pageCount,
                categories: nil,
                imageLinks: candidate.thumbnail.map { .init(thumbnail: $0, smallThumbnail: nil) },
                language: nil, previewLink: nil, infoLink: nil
            )
        )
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
        statusRequestGeneration += 1
        let generation = statusRequestGeneration
        let previous = entry
        entry = entry.withOptimisticStatus(status)
        do {
            let updated = try await service.update(id: entry.id, status: status)
            guard generation == statusRequestGeneration else { return }
            entry = updated.mergingLinkedRequest(from: entry)
        } catch let error as APIError {
            guard generation == statusRequestGeneration else { return }
            entry = previous
            errorMessage = error.errorDescription
        } catch {
            guard generation == statusRequestGeneration else { return }
            entry = previous
            errorMessage = error.localizedDescription
        }
    }

    /// Re-reads the two sync outcomes (Calibre-Web push on the linked request, Hardcover on the
    /// entry) from `GET /api/reading` — the only place `calibrePush` is populated — and leaves
    /// everything else (notes being typed, slider position...) untouched. Best-effort: a failed
    /// refresh just keeps what's on screen.
    func refreshSyncState() async {
        guard let entries = try? await service.list(), let fresh = entries.first(where: { $0.id == entry.id }) else { return }
        entry.linkedRequest = fresh.linkedRequest
        entry.hardcoverSync = fresh.hardcoverSync
    }

    /// Reaching 100% auto-marks the entry as read, whether that came from the in-app reader
    /// finishing the last page (see `BookReaderViewModel.computeProgressPercent`) or from
    /// dragging the progress slider to the end by hand — "Marquer comme lu" stays available as
    /// its own separate action for entries that never reach 100% this way (added without a
    /// linked downloadable file, for instance). Only flips `.unread`/`.reading` → `.read`, never
    /// un-marks an already-read book just because the slider gets dragged back down afterwards.
    func commitProgress() async {
        let shouldMarkRead = readingProgress >= 100 && entry.status != .read
        await apply {
            try await self.service.update(
                id: self.entry.id,
                status: shouldMarkRead ? .read : nil,
                readingProgress: self.readingProgress
            )
        }
    }

    /// Pushes the in-app reader's resume-position locator to the server, for cross-device resume
    /// (see `BookReaderViewModel.currentLocatorJSON`) — committed at the same "reader closed"
    /// point as `commitProgress()`, not continuously.
    func commitLocation(_ locatorJSON: String) async {
        await apply { try await self.service.update(id: self.entry.id, epubLocation: locatorJSON) }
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
