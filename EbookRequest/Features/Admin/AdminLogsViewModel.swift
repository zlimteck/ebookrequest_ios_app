import Foundation
import Observation

@MainActor
@Observable
final class AdminLogsViewModel {
    enum Tab: String, CaseIterable, Identifiable {
        case system = "Système"
        case email = "Emails"
        case downloads = "Téléchargements"
        var id: String { rawValue }
    }

    var selectedTab: Tab = .system
    var systemLogs: [AdminLogEntry] = []
    var emailLogs: [EmailLogEntry] = []
    var isLoading = false
    var errorMessage: String?

    // Download logs — the only tab with real server-side filters and pagination (the other
    // two tabs' server routes don't expose either), so this state stays scoped to this tab.
    var downloadLogs: [DownloadLogEntry] = []
    var downloadConnectorFilter: String?
    var downloadSuccessFilter: Bool?
    var downloadSearchModeFilter: String?
    private var downloadLogsPage = 1
    private var downloadLogsTotalPages = 1
    var isLoadingMoreDownloadLogs = false
    var hasMoreDownloadLogs: Bool { downloadLogsPage < downloadLogsTotalPages }

    private let service: AdminLogsService

    init(client: APIClient) {
        self.service = AdminLogsService(client: client)
    }

    func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            switch selectedTab {
            case .system:
                systemLogs = try await service.systemLogs()
            case .email:
                emailLogs = try await service.emailLogs()
            case .downloads:
                downloadLogsPage = 1
                let result = try await service.downloadLogs(
                    page: 1, connector: downloadConnectorFilter, success: downloadSuccessFilter, searchMode: downloadSearchModeFilter
                )
                downloadLogs = result.logs
                downloadLogsTotalPages = result.pages
            }
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func loadMoreDownloadLogsIfNeeded() async {
        guard selectedTab == .downloads, hasMoreDownloadLogs, !isLoadingMoreDownloadLogs else { return }
        isLoadingMoreDownloadLogs = true
        defer { isLoadingMoreDownloadLogs = false }
        do {
            let result = try await service.downloadLogs(
                page: downloadLogsPage + 1, connector: downloadConnectorFilter, success: downloadSuccessFilter, searchMode: downloadSearchModeFilter
            )
            downloadLogs.append(contentsOf: result.logs)
            downloadLogsPage = result.page
            downloadLogsTotalPages = result.pages
        } catch {
            // Best-effort — leave whatever's already loaded visible rather than surfacing an
            // error for a background "load more" the user didn't explicitly retry.
        }
    }
}
