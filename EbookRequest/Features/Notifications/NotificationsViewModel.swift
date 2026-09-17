import Foundation
import Observation

/// Client-side-only filter — the server's `/history` doesn't take a `seen` query param, so this
/// mirrors `LibraryFilter` (`ReadingLibraryViewModel`)'s pattern of filtering a fully-loaded list
/// in memory rather than re-fetching per filter.
enum NotificationReadFilter: String, CaseIterable, Identifiable, Sendable {
    case all, unseen, seen
    var id: String { rawValue }
    var displayName: String {
        switch self {
        case .all: return "Toutes"
        case .unseen: return "Non lues"
        case .seen: return "Lues"
        }
    }
}

@MainActor
@Observable
final class NotificationsViewModel {
    var items: [NotificationItem] = []
    var searchText: String = ""
    var readFilter: NotificationReadFilter = .all
    var isLoading = false
    var errorMessage: String?

    private let service: NotificationsService

    init(client: APIClient) {
        self.service = NotificationsService(client: client)
    }

    var filteredItems: [NotificationItem] {
        items
            .filter { item in
                switch readFilter {
                case .all: return true
                case .unseen: return !item.seen
                case .seen: return item.seen
                }
            }
            .filter { searchText.isEmpty || $0.title.localizedCaseInsensitiveContains(searchText) || $0.subtitle.localizedCaseInsensitiveContains(searchText) }
    }

    func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            items = try await service.history()
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func markSeen(_ item: NotificationItem) async {
        guard !item.seen else { return }
        do {
            if let request = item.request {
                try await service.markSeen(requestId: request.id, type: item.type)
            } else if let notification = item.notification {
                try await service.markStandaloneSeen(id: notification.id)
            }
            if let index = items.firstIndex(where: { $0.id == item.id }) {
                items[index].seen = true
            }
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
