import Testing
import Foundation
@testable import EbookRequest_Full

struct ModelDecodingTests {
    private func fixtureData(_ name: String) throws -> Data {
        let url = try #require(Bundle(for: BundleToken.self).url(forResource: name, withExtension: "json"))
        return try Data(contentsOf: url)
    }

    private func makeDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }

    @Test func decodesUserFromMeResponse() throws {
        struct MeResponse: Decodable { let success: Bool; let user: User }
        let response = try makeDecoder().decode(MeResponse.self, from: fixtureData("me_response"))
        #expect(response.user.username == "alice")
        #expect(response.user.role == .user)
        #expect(response.user.isAdmin == false)
        #expect(response.user.twoFactor?.enabled == false)
    }

    @Test func decodesAvatarDataURI() throws {
        // 1x1 transparent PNG, base64-encoded.
        let pngBase64 = "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII="
        let user = User(
            id: "1", username: "alice", email: nil, role: .user, emailVerified: nil, kindleEmail: nil,
            avatar: "data:image/png;base64,\(pngBase64)", createdAt: nil, updatedAt: nil, twoFactor: nil,
            notificationPreferences: nil
        )
        let data = try #require(user.avatarImageData)
        #expect(Data(base64Encoded: pngBase64) == data)

        let noAvatar = User(
            id: "1", username: "alice", email: nil, role: .user, emailVerified: nil, kindleEmail: nil,
            avatar: nil, createdAt: nil, updatedAt: nil, twoFactor: nil,
            notificationPreferences: nil
        )
        #expect(noAvatar.avatarImageData == nil)
    }

    @Test func decodesMixedNotificationHistory() throws {
        struct HistoryResponse: Decodable { let success: Bool; let notifications: [NotificationItem] }
        let response = try makeDecoder().decode(HistoryResponse.self, from: fixtureData("notifications_history_response"))
        #expect(response.notifications.count == 3)

        let completed = response.notifications[0]
        #expect(completed.title == "Dune")
        #expect(completed.seen == false)
        #expect(completed.subtitle == "Votre livre est disponible.")

        let adminComment = response.notifications[1]
        #expect(adminComment.title == "Fondation")
        #expect(adminComment.subtitle == "Format PDF uniquement disponible.")

        let deleted = response.notifications[2]
        #expect(deleted.title == "Neuromancien")
        #expect(deleted.request == nil)
        #expect(deleted.notification != nil)
        #expect(deleted.subtitle.contains("supprimée"))
    }

    @Test func decodesAdminStats() throws {
        struct StatsResponse: Decodable { let success: Bool; let data: AdminStats }
        let response = try makeDecoder().decode(StatsResponse.self, from: fixtureData("admin_stats_response"))
        #expect(response.data.users.total == 42)
        #expect(response.data.requests.completionRate == 83)
        #expect(response.data.topUsers.count == 2)
        #expect(response.data.topUsers.first?.username == "alice")
    }

    @Test func decodesAdminUsers() throws {
        let users = try makeDecoder().decode([AdminUser].self, from: fixtureData("admin_users_response"))
        #expect(users.count == 2)
        #expect(users[0].isActiveResolved == true)
        #expect(users[1].isAdmin == true)
        #expect(users[1].isActiveResolved == false)
    }

    @Test func decodesAdminLogs() throws {
        struct LogsResponse: Decodable { let success: Bool; let logs: [AdminLogEntry] }
        let response = try makeDecoder().decode(LogsResponse.self, from: fixtureData("admin_logs_response"))
        let log = try #require(response.logs.first)
        #expect(log.actionDisplayName == "Complétion")
        #expect(log.requestTitle == "Dune")
        #expect(log.targetUser == "alice")
    }

    @Test func decodesInvitations() throws {
        struct InvitationsResponse: Decodable { let success: Bool; let invitations: [Invitation] }
        let response = try makeDecoder().decode(InvitationsResponse.self, from: fixtureData("invitations_response"))
        let invitation = try #require(response.invitations.first)
        #expect(invitation.email == "nouvel@utilisateur.fr")
        #expect(invitation.status == .pending)
    }

    @Test func decodesBookRequestArray() throws {
        let requests = try makeDecoder().decode([BookRequest].self, from: fixtureData("my_requests_response"))
        let request = try #require(requests.first)
        #expect(request.title == "Dune")
        #expect(request.status == .pending)
        #expect(request.format == .epub)
        #expect(request.comments.count == 1)
        #expect(request.unseenCommentsCount == 0)
        #expect(request.isEditableByUser == true)
    }

    @Test func decodesQuota() throws {
        let quota = try makeDecoder().decode(RequestQuota.self, from: fixtureData("quota_response"))
        #expect(quota.limit == 10)
        #expect(quota.used == 3)
        #expect(quota.remaining == 7)
        #expect(quota.unlimited == false)
    }

    @Test func decodesUserStats() throws {
        struct StatsResponse: Decodable { let success: Bool; let stats: UserStats }
        let response = try makeDecoder().decode(StatsResponse.self, from: fixtureData("stats_response"))
        #expect(response.stats.total == 12)
        #expect(response.stats.completed == 8)
        #expect(response.stats.completionRate == 67)
    }

    @Test func decodesReadingEntriesWithMixedRequestIdShapes() throws {
        let entries = try makeDecoder().decode([ReadingEntry].self, from: fixtureData("reading_response"))
        #expect(entries.count == 2)

        let linked = try #require(entries.first)
        #expect(linked.source == .request)
        #expect(linked.linkedRequest?.id == "665f1a2b3c4d5e6f7a8b9c0e")
        #expect(linked.linkedRequest?.hasDownloadableContent == false)
        #expect(linked.status == .unread)
        #expect(linked.readingProgress == 35)

        let manual = entries[1]
        #expect(manual.source == .manual)
        #expect(manual.linkedRequest == nil)
        #expect(manual.status == .read)
        #expect(manual.rating == 5)
    }

    @Test func mergingLinkedRequestKeepsDownloadInfoAfterAnUpdateResponse() throws {
        let entries = try makeDecoder().decode([ReadingEntry].self, from: fixtureData("reading_response"))
        var linked = try #require(entries.first)
        linked.linkedRequest = LinkedRequest(id: linked.linkedRequest!.id, status: .completed, downloadLink: "https://example.test/book.epub", filePath: "")
        #expect(linked.linkedRequest?.hasDownloadableContent == true)

        // Simulate a PUT response, which never repopulates `requestId`.
        let bareUpdateJSON = """
        {"_id":"\(linked.id)","title":"Dune","author":"Frank Herbert","status":"unread","readingProgress":40,"createdAt":"2024-06-01T10:00:00.000Z"}
        """.data(using: .utf8)!
        let bareUpdate = try makeDecoder().decode(ReadingEntry.self, from: bareUpdateJSON)
        #expect(bareUpdate.linkedRequest == nil)

        let merged = bareUpdate.mergingLinkedRequest(from: linked)
        #expect(merged.linkedRequest?.hasDownloadableContent == true)
        #expect(merged.readingProgress == 40)
    }
}

private final class BundleToken {}
