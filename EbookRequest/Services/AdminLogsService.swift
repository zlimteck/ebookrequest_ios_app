import Foundation

struct AdminLogsService {
    let client: APIClient

    private struct SystemLogsResponse: Decodable { let success: Bool; let logs: [AdminLogEntry] }
    private struct EmailLogsResponse: Decodable { let logs: [EmailLogEntry]; let total: Int; let page: Int; let pages: Int }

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
}
