import Foundation

struct NotificationsService {
    let client: APIClient

    private struct HistoryResponse: Decodable { let success: Bool; let notifications: [NotificationItem] }
    private struct MarkSeenPayload: Encodable { let type: String }

    func history() async throws -> [NotificationItem] {
        let response: HistoryResponse = try await client.send(APIEndpoint(path: "/api/notifications/history"))
        return response.notifications
    }

    /// Deliberately derived from `/history` (last 7 days) rather than the server's
    /// `/unseen` endpoint, which has no time window at all: an item that fell out of
    /// `/history` but was never marked seen would count here forever with no way for the
    /// user to ever clear it (nothing in the UI can reach it to mark it seen), showing as
    /// a badge that never goes away even once everything visible is read.
    func unseenCount() async throws -> Int {
        try await history().filter { !$0.seen }.count
    }

    func markSeen(requestId: String, type: String) async throws {
        let endpoint = try APIEndpoint.json(
            "/api/notifications/\(requestId)/seen", method: .post, body: MarkSeenPayload(type: type),
            encoder: await client.jsonEncoder
        )
        try await client.send(endpoint)
    }

    func markStandaloneSeen(id: String) async throws {
        try await client.send(APIEndpoint(path: "/api/notifications/standalone/\(id)/seen", method: .post, contentType: nil))
    }
}
