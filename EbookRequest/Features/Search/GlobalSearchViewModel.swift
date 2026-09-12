import Foundation
import Observation

/// Wraps a fully-resolved model for navigation — `GET /api/search` only returns a slim
/// projection of each match, and there's no by-id endpoint for any of these, so tapping a
/// result re-fetches its owning list and finds the match before pushing a detail screen.
enum GlobalSearchDestination: Identifiable, Hashable {
    case request(BookRequest)
    case adminRequest(BookRequest)
    case reading(ReadingEntry)
    case user(AdminUser)

    var id: String {
        switch self {
        case .request(let r): return "request-\(r.id)"
        case .adminRequest(let r): return "admin-request-\(r.id)"
        case .reading(let e): return "reading-\(e.id)"
        case .user(let u): return "user-\(u.id)"
        }
    }
}

@MainActor
@Observable
final class GlobalSearchViewModel {
    var query = ""
    var results = GlobalSearchResults(demandes: nil, bibliotheque: nil, toutesLesDemandes: nil, utilisateurs: nil)
    var isSearching = false
    var isResolving = false
    var errorMessage: String?
    var destination: GlobalSearchDestination?

    let isAdmin: Bool

    private let searchService: GlobalSearchService
    private let requestsService: RequestsService
    private let adminService: AdminService
    private let readingService: ReadingService
    private let adminUsersService: AdminUsersService

    init(client: APIClient, isAdmin: Bool) {
        self.searchService = GlobalSearchService(client: client)
        self.requestsService = RequestsService(client: client)
        self.adminService = AdminService(client: client)
        self.readingService = ReadingService(client: client)
        self.adminUsersService = AdminUsersService(client: client)
        self.isAdmin = isAdmin
    }

    func search() async {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        guard trimmed.count >= 2 else {
            results = GlobalSearchResults(demandes: nil, bibliotheque: nil, toutesLesDemandes: nil, utilisateurs: nil)
            return
        }
        isSearching = true
        errorMessage = nil
        defer { isSearching = false }
        do {
            results = try await searchService.search(trimmed)
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func openRequest(_ summary: SearchRequestSummary) async {
        await resolve { [requestsService] in
            try await requestsService.myRequests().first { $0.id == summary.id }.map { .request($0) }
        }
    }

    func openAdminRequest(_ summary: SearchRequestSummary) async {
        await resolve { [adminService] in
            try await adminService.allRequests().first { $0.id == summary.id }.map { .adminRequest($0) }
        }
    }

    func openReading(_ summary: SearchReadingSummary) async {
        await resolve { [readingService] in
            try await readingService.list().first { $0.id == summary.id }.map { .reading($0) }
        }
    }

    func openUser(_ summary: SearchUserSummary) async {
        await resolve { [adminUsersService] in
            try await adminUsersService.list().first { $0.id == summary.id }.map { .user($0) }
        }
    }

    private func resolve(_ fetch: @escaping () async throws -> GlobalSearchDestination?) async {
        isResolving = true
        errorMessage = nil
        defer { isResolving = false }
        do {
            guard let match = try await fetch() else {
                errorMessage = "Introuvable : il a peut-être été supprimé entre-temps."
                return
            }
            destination = match
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
