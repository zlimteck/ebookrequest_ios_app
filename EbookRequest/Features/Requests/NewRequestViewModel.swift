import Foundation
import Observation

enum SearchSource: String, CaseIterable, Identifiable, Sendable {
    case googleBooks, valentine, fourtoutici, prowlarr, manual
    var id: String { rawValue }
    var displayName: String {
        switch self {
        case .googleBooks: return "Google Books"
        case .valentine: return "Valentine"
        case .fourtoutici: return "Fourtoutici"
        case .prowlarr: return "Prowlarr"
        case .manual: return "Manuel"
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
    /// `launched` (Prowlarr only): the torrent grab started but hasn't finished — the request
    /// stays pending, completed later by the server's own polling cron.
    case succeeded(String)
    case launched(String)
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
    var isProwlarrAvailable = false
    var isManualModeAvailable = false

    // Manual entry mode — every field filled by hand, no Google Books result required.
    var manualTitle = ""
    var manualAuthor = ""
    var manualLink = ""
    var manualDescription = ""
    var manualPublishedDate = ""
    var manualThumbnail: String?
    var manualPageCount: Int?
    var isFetchingManualMetadata = false
    var manualMetadataResults: [GoogleBookResult] = []
    var manualMetadataError: String?

    // Direct-search results
    var valentineTitleResults: [ValentineTitleResult] = []
    var valentineMatches: [ValentineMatch] = []
    var fourtouticiResults: [FourtouticiResult] = []
    var prowlarrResults: [ProwlarrResult] = []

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

    // Admin-only: submit this request on behalf of another user.
    var adminUsers: [AdminUser] = []
    var adminTargetUserId: String?

    private let booksSearchService: BooksSearchService
    private let requestsService: RequestsService
    private let directSearchService: DirectSearchService
    private let calibreService: CalibreService
    private let adminUsersService: AdminUsersService

    init(client: APIClient, initialQuery: String = "", isAdmin: Bool = false) {
        self.booksSearchService = BooksSearchService(client: client)
        self.requestsService = RequestsService(client: client)
        self.directSearchService = DirectSearchService(client: client)
        self.calibreService = CalibreService(client: client)
        self.adminUsersService = AdminUsersService(client: client)
        self.isAdmin = isAdmin
        self.query = initialQuery
    }

    func loadGates() async {
        async let direct = directSearchService.directSearchEnabled()
        async let valentine = directSearchService.valentineSourceEnabled()
        async let fourtoutici = directSearchService.fourtouticiSourceEnabled()
        async let prowlarr = directSearchService.prowlarrSourceEnabled()
        async let manual = directSearchService.manualModeEnabled()
        async let calibre = calibreService.config()
        isDirectSearchAvailable = (try? await direct) ?? false
        isValentineAvailable = (try? await valentine) ?? false
        isFourtouticiAvailable = (try? await fourtoutici) ?? false
        isProwlarrAvailable = (try? await prowlarr) ?? false
        isManualModeAvailable = (try? await manual) ?? true
        if let config = try? await calibre, config.enabled {
            calibreEnabled = true
            calibreShelves = config.shelves
            if let saved = UserDefaults.standard.stringArray(forKey: Self.selectedShelvesDefaultsKey) {
                selectedShelves = Set(saved).intersection(calibreShelves.map(\.name))
            }
        }
        if isAdmin {
            async let targets = requestsService.calibreShelfTargets()
            async let users = adminUsersService.list()
            shelfTargetUsers = (try? await targets) ?? []
            adminUsers = (try? await users) ?? []
        }
    }

    /// Persisted across requests — a user who always pushes to the same shelf(s) shouldn't have
    /// to reselect them every time. Shared across accounts on the same device (simple, matches
    /// `lastServerURL`'s style); harmless since `loadGates()` intersects with what's actually
    /// available for the current account before applying it.
    private static let selectedShelvesDefaultsKey = "newRequestSelectedShelves"

    func toggleOwnShelf(_ name: String) {
        if selectedShelves.contains(name) {
            selectedShelves.remove(name)
        } else {
            selectedShelves.insert(name)
        }
        UserDefaults.standard.set(Array(selectedShelves), forKey: Self.selectedShelvesDefaultsKey)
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

    /// Whether anything in the "Options avancées" sheet (shelves, extra-user pushes, or the
    /// admin "submit on behalf of" picker) is currently set — drives the toolbar button's
    /// filled/outline icon state.
    var hasAdvancedOptionsSelection: Bool {
        !selectedShelves.isEmpty || extraShelfSelections.values.contains { !$0.isEmpty } || adminTargetUserId != nil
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
            prowlarrResults = []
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
            case .prowlarr:
                prowlarrResults = try await directSearchService.searchProwlarr(trimmed)
            case .manual:
                break // No search — the manual form is filled by hand, see `fetchManualMetadata()`.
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

    /// No author field for Prowlarr results (see `ProwlarrResult`'s doc comment) — left empty,
    /// the server extracts one from the release title itself if possible.
    func directDownload(_ result: ProwlarrResult) async {
        await performDirectDownload(
            source: .prowlarr(guid: result.guid, indexerId: result.indexerId, downloadUrl: result.downloadUrl),
            title: result.title, author: ""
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
                selectedShelves: shelfSelectionPayload, extraShelfTargets: extraShelfTargetsPayload,
                targetUserId: adminTargetUserId
            )
            if result.success && result.isAsync {
                directDownloadState = .launched(result.request.title)
            } else if result.success {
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
            extraShelfTargets: extraShelfTargetsPayload,
            targetUserId: adminTargetUserId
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

    // MARK: Manual entry mode

    /// Looks up the current title/author on Google Books, so the rest of the manual form
    /// (description, cover, page count, release date) can be filled from a real match instead
    /// of typed by hand — reuses the exact same search already used by the Google Books source.
    func fetchManualMetadata() async {
        let title = manualTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        let author = manualAuthor.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, !author.isEmpty else { return }
        isFetchingManualMetadata = true
        manualMetadataError = nil
        manualMetadataResults = []
        defer { isFetchingManualMetadata = false }
        do {
            let results = try await booksSearchService.search(query: title, author: author)
            manualMetadataResults = results
            if results.isEmpty {
                manualMetadataError = "Aucun résultat trouvé."
            }
        } catch let error as APIError {
            manualMetadataError = error.errorDescription
        } catch {
            manualMetadataError = error.localizedDescription
        }
    }

    func applyManualMetadata(_ book: GoogleBookResult) {
        let info = book.volumeInfo
        manualTitle = info.title
        if !book.authorsText.isEmpty { manualAuthor = book.authorsText }
        if let link = info.previewLink ?? info.infoLink { manualLink = link }
        if let description = info.description { manualDescription = description }
        if let publishedDate = info.publishedDate { manualPublishedDate = publishedDate }
        manualThumbnail = info.imageLinks?.thumbnail
        manualPageCount = info.pageCount
        manualMetadataResults = []
    }

    private func isValidHTTPLink(_ text: String) -> Bool {
        guard let url = URL(string: text.trimmingCharacters(in: .whitespacesAndNewlines)) else { return false }
        return url.scheme == "http" || url.scheme == "https"
    }

    var canSubmitManual: Bool {
        !manualTitle.trimmingCharacters(in: .whitespaces).isEmpty
            && !manualAuthor.trimmingCharacters(in: .whitespaces).isEmpty
            && isValidHTTPLink(manualLink)
            && !isSubmitting
    }

    func submitManual() async -> Bool {
        guard canSubmitManual else { return false }
        isSubmitting = true
        submitError = nil
        defer { isSubmitting = false }

        let description = manualDescription.trimmingCharacters(in: .whitespacesAndNewlines)
        let publishedDate = manualPublishedDate.trimmingCharacters(in: .whitespacesAndNewlines)
        let payload = NewRequestPayload(
            title: manualTitle.trimmingCharacters(in: .whitespaces),
            author: manualAuthor.trimmingCharacters(in: .whitespaces),
            link: manualLink.trimmingCharacters(in: .whitespacesAndNewlines),
            thumbnail: manualThumbnail,
            description: description.isEmpty ? nil : description,
            pageCount: manualPageCount,
            publishedDate: publishedDate.isEmpty ? nil : publishedDate,
            format: format,
            category: category,
            selectedShelves: shelfSelectionPayload,
            extraShelfTargets: extraShelfTargetsPayload,
            targetUserId: adminTargetUserId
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
