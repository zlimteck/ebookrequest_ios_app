import Foundation

struct AdminLogsService {
    let client: APIClient

    private struct SystemLogsResponse: Decodable { let success: Bool; let logs: [AdminLogEntry] }
    private struct EmailLogsResponse: Decodable { let logs: [EmailLogEntry]; let total: Int; let page: Int; let pages: Int }
    private struct DownloadLogsResponse: Decodable { let logs: [DownloadLogEntry]; let total: Int; let page: Int; let pages: Int }

    func systemLogs(limit: Int = 50) async throws -> [AdminLogEntry] {
        let response: SystemLogsResponse = try await client.send(
            APIEndpoint(path: "/api/admin/logs", queryItems: [URLQueryItem(name: "limit", value: "\(limit)")])
        )
        return response.logs
    }

    func emailLogs(page: Int = 1, limit: Int = 50) async throws -> [EmailLogEntry] {
        let response: EmailLogsResponse = try await client.send(
            APIEndpoint(path: "/api/admin/email-logs", queryItems: [
                URLQueryItem(name: "page", value: "\(page)"),
                URLQueryItem(name: "limit", value: "\(limit)"),
            ])
        )
        return response.logs
    }

    /// `connector`/`success`/`searchMode` are all optional server-side filters — `nil` omits
    /// the corresponding query item entirely rather than sending an empty value.
    struct DownloadLogsPage { let logs: [DownloadLogEntry]; let page: Int; let pages: Int }

    func downloadLogs(
        page: Int = 1,
        limit: Int = 50,
        connector: String? = nil,
        success: Bool? = nil,
        searchMode: String? = nil
    ) async throws -> DownloadLogsPage {
        var queryItems = [
            URLQueryItem(name: "page", value: "\(page)"),
            URLQueryItem(name: "limit", value: "\(limit)"),
        ]
        if let connector { queryItems.append(URLQueryItem(name: "connector", value: connector)) }
        if let success { queryItems.append(URLQueryItem(name: "success", value: success ? "true" : "false")) }
        if let searchMode { queryItems.append(URLQueryItem(name: "searchMode", value: searchMode)) }

        let response: DownloadLogsResponse = try await client.send(APIEndpoint(path: "/api/admin/download-logs", queryItems: queryItems))
        return DownloadLogsPage(logs: response.logs, page: response.page, pages: response.pages)
    }
}
