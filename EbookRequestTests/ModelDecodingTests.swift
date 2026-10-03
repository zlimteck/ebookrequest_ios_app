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
            notificationPreferences: nil, showProfileTitle: nil
        )
        let data = try #require(user.avatarImageData)
        #expect(Data(base64Encoded: pngBase64) == data)

        let noAvatar = User(
            id: "1", username: "alice", email: nil, role: .user, emailVerified: nil, kindleEmail: nil,
            avatar: nil, createdAt: nil, updatedAt: nil, twoFactor: nil,
            notificationPreferences: nil, showProfileTitle: nil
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

    @Test func decodesDiscoveredCalibreShelvesWithNumericIds() throws {
        // The server returns Calibre's integer shelf ids as JSON numbers (nextgen API and classic
        // scraping alike) — decoding them as strings used to fail the whole response.
        let json = #"{"shelves":[{"id":3,"name":"À lire"},{"id":"7","name":"Favoris"}],"detectedFlavor":"classic"}"#
        let response = try makeDecoder().decode(CalibreShelvesResponse.self, from: Data(json.utf8))
        #expect(response.shelves.map(\.id) == ["3", "7"])
        #expect(response.shelves.map(\.name) == ["À lire", "Favoris"])
        #expect(response.detectedFlavor == "classic")

        let empty = try makeDecoder().decode(CalibreShelvesResponse.self, from: Data(#"{"shelves":[],"detectedFlavor":"nextgen"}"#.utf8))
        #expect(empty.shelves.isEmpty)
    }

    @Test func decodesCalibreShelfPushResultWithNumericBookId() throws {
        let numeric = try makeDecoder().decode(
            CalibreShelfPushResult.self,
            from: Data(#"{"succeeded":["À lire"],"removed":[],"failed":[{"name":"Favoris","action":"add"}],"calibreBookId":42}"#.utf8)
        )
        #expect(numeric.calibreBookId == "42")
        #expect(numeric.succeeded == ["À lire"])
        #expect(numeric.failed?.first?.name == "Favoris")

        // Absent and explicit null both mean "no id", not a decoding failure.
        let absent = try makeDecoder().decode(CalibreShelfPushResult.self, from: Data(#"{"succeeded":[]}"#.utf8))
        #expect(absent.calibreBookId == nil)
        let null = try makeDecoder().decode(CalibreShelfPushResult.self, from: Data(#"{"calibreBookId":null}"#.utf8))
        #expect(null.calibreBookId == nil)
    }

    @Test func decodesBookRequestSourceLinkFields() throws {
        // Older fixture, no `sourceLink`/`sourceConnector` keys at all — must decode to `nil`,
        // not fail the whole array (these are server fields added 2026-10-03).
        let legacy = try makeDecoder().decode([BookRequest].self, from: fixtureData("my_requests_response"))
        #expect(legacy.first?.sourceLink == nil)
        #expect(legacy.first?.sourceConnector == nil)
        #expect(legacy.first?.sourceConnectorLabel == nil)

        let json = """
        {"_id":"r1","username":"bob","author":"Frank Herbert","title":"Dune","link":"",
         "sourceLink":"https://valentine.wtf/book/42","sourceConnector":"valentine",
         "thumbnail":"","description":"","pageCount":0,"publishedDate":"","seriesName":"","seriesIndex":null,
         "downloadLink":"","filePath":"","status":"completed","downloadedAt":null,"completedAt":null,
         "canceledAt":null,"cancelReason":null,"reportedAt":null,"reportReason":null,"adminComment":"",
         "userComment":"","comments":[],"format":"epub","category":"ebook",
         "createdAt":"2024-06-01T10:00:00.000Z","updatedAt":null}
        """.data(using: .utf8)!
        let request = try makeDecoder().decode(BookRequest.self, from: json)
        #expect(request.sourceLink == "https://valentine.wtf/book/42")
        #expect(request.sourceConnectorLabel == "Valentine")
    }

    @Test func buildsInfoLinksRowItemsWithTheWebsPriorityOrder() throws {
        func request(link: String, sourceLink: String?, sourceConnector: String?) throws -> BookRequest {
            let sourceLinkField = sourceLink.map { "\"sourceLink\":\"\($0)\"," } ?? ""
            let sourceConnectorField = sourceConnector.map { "\"sourceConnector\":\"\($0)\"," } ?? ""
            let json = """
            {"_id":"r1","username":"bob","author":"Frank Herbert","title":"Dune","link":"\(link)",
             \(sourceLinkField)\(sourceConnectorField)
             "thumbnail":"","description":"","pageCount":0,"publishedDate":"","seriesName":"","seriesIndex":null,
             "downloadLink":"","filePath":"","status":"completed","downloadedAt":null,"completedAt":null,
             "canceledAt":null,"cancelReason":null,"reportedAt":null,"reportReason":null,"adminComment":"",
             "userComment":"","comments":[],"format":"epub","category":"ebook",
             "createdAt":"2024-06-01T10:00:00.000Z","updatedAt":null}
            """.data(using: .utf8)!
            return try makeDecoder().decode(BookRequest.self, from: json)
        }

        // Direct-search request, no Google Books link recovered yet: source link + Google Books
        // + Hardcover search fallbacks, no redundant generic "link" row (it's empty).
        let direct = try request(link: "", sourceLink: "https://valentine.wtf/book/42", sourceConnector: "valentine")
        let shown = InfoLinksRow.items(for: direct, showsSourceLink: true)
        #expect(shown.map(\.label) == ["Valentine", "Google Books", "Hardcover"])
        #expect(shown[0].url.absoluteString == "https://valentine.wtf/book/42")
        #expect(shown[1].url.host == "www.google.com")
        #expect(shown[2].url.host == "hardcover.app")

        // Not allowed to show the source link (shared admin account) — falls through to the
        // generic fallbacks only, same request otherwise.
        let hidden = InfoLinksRow.items(for: direct, showsSourceLink: false)
        #expect(hidden.map(\.label) == ["Google Books", "Hardcover"])

        // A real Google Books link recovered after the fact: the generic "link" row is skipped
        // (already covered by the dedicated Google Books button), which reuses that exact URL
        // instead of building a search.
        let recovered = try request(link: "https://books.google.com/books?id=abc", sourceLink: "https://valentine.wtf/book/42", sourceConnector: "valentine")
        let recoveredItems = InfoLinksRow.items(for: recovered, showsSourceLink: true)
        #expect(recoveredItems.map(\.label) == ["Valentine", "Google Books", "Hardcover"])
        #expect(recoveredItems[1].url.absoluteString == "https://books.google.com/books?id=abc")

        // An Amazon link stored directly (share-extension request): shown under its own guessed
        // label, in addition to the Google Books/Hardcover search fallbacks.
        let amazon = try request(link: "https://amazon.fr/dp/123", sourceLink: nil, sourceConnector: nil)
        let amazonItems = InfoLinksRow.items(for: amazon, showsSourceLink: true)
        #expect(amazonItems.map(\.label) == ["Amazon", "Google Books", "Hardcover"])

        // The Share Extension's `extractLink` often captures Amazon's own shortened domain
        // instead of the canonical `amazon.fr/…` one — must still read as "Amazon", not fall
        // through to the generic "Fiche".
        let amazonShort = try request(link: "https://amzn.to/abc123", sourceLink: nil, sourceConnector: nil)
        #expect(InfoLinksRow.items(for: amazonShort, showsSourceLink: true).map(\.label) == ["Amazon", "Google Books", "Hardcover"])

        // An unrecognized domain falls back to a standalone "Fiche" (not "la fiche", which read
        // fine inside a sentence but not as a bare button label).
        let unknown = try request(link: "https://example.test/book/42", sourceLink: nil, sourceConnector: nil)
        #expect(InfoLinksRow.items(for: unknown, showsSourceLink: true).map(\.label) == ["Fiche", "Google Books", "Hardcover"])
    }

    @Test func decodesPerBookSyncBadgeStates() throws {
        func entry(calibre: String, hardcover: String) -> Data {
            """
            {"_id":"e1","title":"Dune","author":"Frank Herbert","status":"unread","createdAt":"2024-06-01T10:00:00.000Z",
             "hardcoverSync":\(hardcover),
             "requestId":{"_id":"r1","status":"completed","filePath":"books/dune.epub","calibrePush":\(calibre)}}
            """.data(using: .utf8)!
        }

        let partial = try makeDecoder().decode(
            ReadingEntry.self,
            from: entry(calibre: #"{"status":"partial","error":"étagère introuvable"}"#, hardcover: #"{"status":"synced","error":""}"#)
        )
        #expect(partial.calibreSyncState == .partial)
        #expect(partial.linkedRequest?.calibrePush?.error == "étagère introuvable")
        #expect(partial.hardcoverSyncState == .success)

        let failed = try makeDecoder().decode(
            ReadingEntry.self, from: entry(calibre: #"{"status":"failed","error":"timeout"}"#, hardcover: #"{"status":"error","error":"clé invalide"}"#)
        )
        #expect(failed.calibreSyncState == .failed)
        #expect(failed.hardcoverSyncState == .failed)

        // Never attempted (`status: null`) and a status value the app doesn't know yet: no badge,
        // and crucially no decoding failure for the whole entry.
        let neverSynced = try makeDecoder().decode(
            ReadingEntry.self, from: entry(calibre: #"{"status":null,"error":null}"#, hardcover: #"{"status":null,"error":""}"#)
        )
        #expect(neverSynced.calibreSyncState == nil)
        #expect(neverSynced.hardcoverSyncState == nil)

        let futureValue = try makeDecoder().decode(
            ReadingEntry.self, from: entry(calibre: #"{"status":"queued","error":null}"#, hardcover: #"{"status":"pending"}"#)
        )
        #expect(futureValue.calibreSyncState == nil)
        #expect(futureValue.hardcoverSyncState == nil)

        // OfflineCache round-trip keeps the badges (`encode(to:)` is hand-written).
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let reencoded = try makeDecoder().decode(ReadingEntry.self, from: encoder.encode(failed))
        #expect(reencoded.calibreSyncState == .failed)
        #expect(reencoded.hardcoverSyncState == .failed)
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
