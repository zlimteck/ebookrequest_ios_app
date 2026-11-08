import Foundation
import Observation

@MainActor
@Observable
final class ConnectorsSearchViewModel {
    struct ConnectorState {
        var disabled = false
        var unavailable = false
    }

    var query: String
    var isSearching = false
    var hasSearched = false
    var downloadingId: String?
    var errorMessage: String?
    /// Set once a download succeeds — the sheet dismisses and the caller refreshes the request.
    var didComplete = false

    var valentineQuota: ConnectorValentineQuota?
    var valentineResults: [AdminValentineSearchResult] = []
    var valentineState = ConnectorState()

    var annasResults: [AdminMirrorSearchResult] = []
    var annasState = ConnectorState()
    var annasManualSearchUrl: String?

    var libgenResults: [AdminMirrorSearchResult] = []
    var libgenState = ConnectorState()

    var fourtouticiResults: [AdminFourtouticiSearchResult] = []
    var fourtouticiState = ConnectorState()

    /// Search-only — no `download(ultimZone:)`, see `ConnectorsSearchView`'s row for this one
    /// (just an "Ouvrir le topic" link, matching the web admin's own minimal result row).
    var ultimZoneResults: [AdminUltimZoneSearchResult] = []
    var ultimZoneState = ConnectorState()

    var prowlarrResults: [ProwlarrResult] = []
    var prowlarrState = ConnectorState()

    private let requestId: String
    private let service: ConnectorsSearchService

    init(requestId: String, initialQuery: String, client: APIClient) {
        self.requestId = requestId
        self.query = initialQuery
        self.service = ConnectorsSearchService(client: client)
    }

    func loadQuota() async {
        valentineQuota = try? await service.valentineQuota()
    }

    func search() async {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        isSearching = true
        hasSearched = true
        defer { isSearching = false }

        async let valentine = try? service.searchValentine(query: trimmed)
        async let annas = try? service.searchAnnasArchive(query: trimmed)
        async let libgen = try? service.searchLibgen(query: trimmed)
        async let fourtoutici = try? service.searchFourtoutici(query: trimmed)
        async let ultimZone = try? service.searchUltimZone(query: trimmed)
        async let prowlarr = try? service.searchProwlarr(query: trimmed)
        let (valentineResponse, annasResponse, libgenResponse, fourtouticiResponse, ultimZoneResponse, prowlarrResponse) = await (valentine, annas, libgen, fourtoutici, ultimZone, prowlarr)

        valentineResults = valentineResponse?.results ?? []
        valentineState = ConnectorState(disabled: valentineResponse?.disabled ?? false, unavailable: valentineResponse?.unavailable ?? (valentineResponse == nil))

        annasResults = annasResponse?.results ?? []
        annasState = ConnectorState(disabled: annasResponse?.disabled ?? false, unavailable: annasResponse?.unavailable ?? (annasResponse == nil))
        annasManualSearchUrl = annasResponse?.manualSearchUrl

        libgenResults = libgenResponse?.results ?? []
        libgenState = ConnectorState(disabled: libgenResponse?.disabled ?? false, unavailable: libgenResponse?.unavailable ?? (libgenResponse == nil))

        fourtouticiResults = fourtouticiResponse?.results ?? []
        fourtouticiState = ConnectorState(disabled: fourtouticiResponse?.disabled ?? false, unavailable: fourtouticiResponse?.unavailable ?? (fourtouticiResponse == nil))

        ultimZoneResults = ultimZoneResponse?.results ?? []
        ultimZoneState = ConnectorState(disabled: ultimZoneResponse?.disabled ?? false, unavailable: ultimZoneResponse?.unavailable ?? (ultimZoneResponse == nil))

        prowlarrResults = prowlarrResponse?.results ?? []
        prowlarrState = ConnectorState(disabled: prowlarrResponse?.disabled ?? false, unavailable: prowlarrResponse?.unavailable ?? (prowlarrResponse == nil))
    }

    func download(valentine result: AdminValentineSearchResult) async {
        await runDownload(id: result.id) {
            try await self.service.downloadFromValentine(requestId: self.requestId, ebookId: result.id)
        }
    }

    func download(mirror result: AdminMirrorSearchResult) async {
        await runDownload(id: result.id) {
            try await self.service.downloadFromMirror(requestId: self.requestId, md5: result.md5, format: result.format)
        }
    }

    func download(fourtoutici result: AdminFourtouticiSearchResult) async {
        await runDownload(id: result.id) {
            try await self.service.downloadFromFourtoutici(requestId: self.requestId, fileId: result.fileId)
        }
    }

    func download(prowlarr result: ProwlarrResult) async {
        await runDownload(id: result.id) {
            try await self.service.downloadFromProwlarr(requestId: self.requestId, result: result)
        }
    }

    private func runDownload(id: String, _ operation: @escaping () async throws -> Void) async {
        downloadingId = id
        errorMessage = nil
        defer { downloadingId = nil }
        do {
            try await operation()
            didComplete = true
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
