import Foundation
import Observation

enum SearchSource: String, CaseIterable, Identifiable, Sendable {
    case googleBooks, valentine, fourtoutici
    var id: String { rawValue }
    var displayName: String {
        switch self {
        case .googleBooks: return "Google Books"
        case .valentine: return "Valentine"
        case .fourtoutici: return "Fourtoutici"
        }
    }
}

enum GoogleSearchMode: String, CaseIterable, Identifiable, Sendable {
    case title, author, titleAndAuthor
    var id: String { rawValue }
    var displayName: String {
        switch self {
        case .title: return "Titre"
        case .author: return "Auteur"
        case .titleAndAuthor: return "Titre + auteur"
        }
    }
}

enum ValentineSearchMode: String, CaseIterable, Identifiable, Sendable {
    case title, author, series
    var id: String { rawValue }
    var displayName: String {
        switch self {
        case .title: return "Titre"
        case .author: return "Auteur"
        case .series: return "Série"
        }
    }
}

enum DirectDownloadState: Equatable {
    case idle
    case downloading
    case succeeded(String)
    case failed(String)
}

@MainActor
@Observable
final class NewRequestViewModel {
    enum Step {
        case search
        case form
    }

    var step: Step = .search
    var query: String = ""
    var results: [GoogleBookResult] = []
    var isSearching = false
    var searchError: String?

    // Source/mode selection
    var source: SearchSource = .googleBooks
    var googleMode: GoogleSearchMode = .title
    var valentineMode: ValentineSearchMode = .title
    /// Second field only shown/used in `.titleAndAuthor` mode — `query` still carries the title.
    var googleAuthorQuery: String = ""

    // Gates — whether "recherche directe" (and each of its sources) is enabled server-side.
    var isDirectSearchAvailable = false
    var isValentineAvailable = false
    var isFourtouticiAvailable = false

    // Direct-search results
    var valentineTitleResults: [ValentineTitleResult] = []
    var valentineMatches: [ValentineMatch] = []
    var fourtouticiResults: [FourtouticiResult] = []

    // Valentine two-step listing (author/série match → its books)
    var valentineListing: [ValentineListingBook] = []
    var valentineListingTitle = ""
    var isLoadingListing = false

    var directDownloadState: DirectDownloadState = .idle

    var selectedBook: GoogleBookResult?
    var format: RequestFormat = .unspecified
    var category: RequestCategory = .ebook
    var duplicateWarning: String?
    var availabilityMessage: String?
    var isSubmitting = false
    var submitError: String?

    // Calibre-Web shelf selection — shown only if the requester has it enabled with shelves
    // configured; `nil`/empty selection lets the server fall back to their default shelf.
    var calibreEnabled = false
    var calibreShelves: [CalibreShelf] = []
    var selectedShelves: Set<String> = []

    // Admin-only: also push a copy to other Calibre-Web-enabled users' shelves.
    let isAdmin: Bool
    var shelfTargetUsers: [CalibreShelfTargetUser] = []
    var extraShelfSelections: [String: Set<String>] = [:]

    private let booksSearchService: BooksSearchService
    private let requestsService: RequestsService
    private let directSearchService: DirectSearchService
    private let calibreService: CalibreService

    init(client: APIClient, initialQuery: String = "", isAdmin: Bool = false) {
        self.booksSearchService = BooksSearchService(client: client)
        self.requestsService = RequestsService(client: client)
        self.directSearchService = DirectSearchService(client: client)
        self.calibreService = CalibreService(client: client)
        self.isAdmin = isAdmin
        self.query = initialQuery
    }

    func loadGates() async {
        async let direct = directSearchService.directSearchEnabled()
        async let valentine = directSearchService.valentineSourceEnabled()
        async let fourtoutici = directSearchService.fourtouticiSourceEnabled()
        async let calibre = calibreService.config()
        isDirectSearchAvailable = (try? await direct) ?? false
        isValentineAvailable = (try? await valentine) ?? false
        isFourtouticiAvailable = (try? await fourtoutici) ?? false
        if let config = try? await calibre, config.enabled {
            calibreEnabled = true
            calibreShelves = config.shelves
        }
        if isAdmin {
            shelfTargetUsers = (try? await requestsService.calibreShelfTargets()) ?? []
        }
    }

    func toggleOwnShelf(_ name: String) {
        if selectedShelves.contains(name) {
            selectedShelves.remove(name)
        } else {
            selectedShelves.insert(name)
        }
    }

    func toggleExtraShelf(userId: String, shelf: String) {
        var set = extraShelfSelections[userId] ?? []
        if set.contains(shelf) {
            set.remove(shelf)
        } else {
            set.insert(shelf)
        }
        extraShelfSelections[userId] = set
    }

    private var shelfSelectionPayload: [String]? {
        selectedShelves.isEmpty ? nil : Array(selectedShelves)
    }

    var hasShelfSelection: Bool {
        !selectedShelves.isEmpty || extraShelfSelections.values.contains { !$0.isEmpty }
    }

    private var extraShelfTargetsPayload: [ExtraShelfTarget]? {
        let targets = extraShelfSelections.compactMap { userId, shelves -> ExtraShelfTarget? in
            shelves.isEmpty ? nil : ExtraShelfTarget(userId: userId, shelves: Array(shelves))
        }
        return targets.isEmpty ? nil : targets
    }

    func search() async {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else {
            results = []
            valentineTitleResults = []
            valentineMatches = []
            fourtouticiResults = []
            return
        }
        isSearching = true
        searchError = nil
        defer { isSearching = false }
        do {
            switch source {
            case .googleBooks:
                switch googleMode {
                case .title:
                    results = try await booksSearchService.search(query: trimmed)
                case .author:
                    results = try await booksSearchService.searchByAuthor(trimmed)
                case .titleAndAuthor:
                    let author = googleAuthorQuery.trimmingCharacters(in: .whitespacesAndNewlines)
                    results = try await booksSearchService.search(query: trimmed, author: author.isEmpty ? nil : author)
                }
            case .valentine:
                switch valentineMode {
                case .title:
                    valentineTitleResults = try await directSearchService.searchValentineTitles(trimmed)
                case .author:
                    valentineMatches = try await directSearchService.searchValentineMatches(trimmed, mode: "author")
                case .series:
                    valentineMatches = try await directSearchService.searchValentineMatches(trimmed, mode: "series")
                }
            case .fourtoutici:
                fourtouticiResults = try await directSearchService.searchFourtoutici(trimmed)
            }
        } catch let error as APIError {
            searchError = error.errorDescription
        } catch {
            searchError = error.localizedDescription
        }
    }

    func openValentineMatch(_ match: ValentineMatch) async {
        isLoadingListing = true
        searchError = nil
        valentineListing = []
        defer { isLoadingListing = false }
        do {
            let type = valentineMode == .series ? "series" : "author"
            valentineListing = try await directSearchService.valentineListingBooks(type: type, url: match.url, name: match.name)
            valentineListingTitle = match.name
        } catch let error as APIError {
            searchError = error.errorDescription
        } catch {
            searchError = error.localizedDescription
        }
    }

    func directDownload(_ result: ValentineTitleResult) async {
        await performDirectDownload(
            source: .valentine(ebookId: result.id), title: result.title, author: result.author ?? "Auteur inconnu"
        )
    }

    func directDownload(_ book: ValentineListingBook) async {
        await performDirectDownload(
            source: .valentine(ebookId: book.id), title: book.title, author: book.author ?? valentineListingTitle
        )
    }

    func directDownload(_ result: FourtouticiResult) async {
        await performDirectDownload(
            source: .fourtoutici(fileId: result.id), title: result.title, author: result.author ?? "Auteur inconnu"
        )
    }

    /// Same "déjà disponible" check as the Google Books flow (`select(_:)` below), reused
    /// here for the direct-search confirmation — RSS/Valentine/Anna's Archive checked in
    /// parallel server-side (`POST /api/availability/check`).
    func checkAvailabilityMessage(title: String, author: String) async -> String? {
        guard let result = try? await requestsService.checkAvailability(title: title, author: author), result.available else {
            return nil
        }
        return result.message ?? "Ce livre semble déjà disponible."
    }

    /// Same duplicate check as the Google Books flow, reused for the direct-search
    /// confirmation — blocks the "Créer et télécharger" button, doesn't just warn.
    func checkDuplicateWarning(title: String, author: String) async -> String? {
        guard let result = try? await requestsService.checkDuplicate(title: title, author: author), result.duplicate else {
            return nil
        }
        return "Une demande existe déjà pour ce livre (statut : \(result.status?.displayName ?? "inconnu"))."
    }

    private func performDirectDownload(source: DirectDownloadSource, title: String, author: String) async {
        directDownloadState = .downloading
        do {
            let result = try await directSearchService.directDownload(
                source: source, title: title, author: author, category: category,
                selectedShelves: shelfSelectionPayload, extraShelfTargets: extraShelfTargetsPayload
            )
            if result.success {
                directDownloadState = .succeeded(result.request.title)
            } else {
                directDownloadState = .failed(result.error ?? "Le téléchargement a échoué : la demande reste en attente, réessayable depuis « Mes demandes ».")
            }
        } catch let error as APIError {
            directDownloadState = .failed(error.errorDescription ?? "Erreur inconnue.")
        } catch {
            directDownloadState = .failed(error.localizedDescription)
        }
    }

    func select(_ book: GoogleBookResult) {
        selectedBook = book
        category = .ebook
        format = .unspecified
        duplicateWarning = nil
        availabilityMessage = nil
        step = .form

        Task {
            async let duplicate = requestsService.checkDuplicate(title: book.volumeInfo.title, author: book.authorsText)
            async let availability = requestsService.checkAvailability(title: book.volumeInfo.title, author: book.authorsText)

            if let duplicateResult = try? await duplicate, duplicateResult.duplicate {
                duplicateWarning = "Une demande existe déjà pour ce livre (statut : \(duplicateResult.status?.displayName ?? "inconnu")). Choisissez un autre livre pour continuer."
            }
            if let availabilityResult = try? await availability, availabilityResult.available {
                availabilityMessage = availabilityResult.message ?? "Ce livre semble déjà disponible."
            }
        }
    }

    func submit() async -> Bool {
        guard let selectedBook else { return false }
        isSubmitting = true
        submitError = nil
        defer { isSubmitting = false }

        let info = selectedBook.volumeInfo
        let payload = NewRequestPayload(
            title: info.title,
            author: selectedBook.authorsText.isEmpty ? "Auteur inconnu" : selectedBook.authorsText,
            link: info.previewLink ?? info.infoLink ?? "",
            thumbnail: info.imageLinks?.thumbnail,
            description: info.description,
            pageCount: info.pageCount,
            publishedDate: info.publishedDate,
            format: format,
            category: category,
            selectedShelves: shelfSelectionPayload,
            extraShelfTargets: extraShelfTargetsPayload
        )

        do {
            try await requestsService.create(payload)
            return true
        } catch let error as APIError {
            submitError = error.errorDescription
            return false
        } catch {
            submitError = error.localizedDescription
            return false
        }
    }
}
