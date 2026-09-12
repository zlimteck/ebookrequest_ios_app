import Foundation
import Observation

@MainActor
@Observable
final class NotificationsViewModel {
    var items: [NotificationItem] = []
    var isLoading = false
    var errorMessage: String?

    private let service: NotificationsService

    init(client: APIClient) {
        self.service = NotificationsService(client: client)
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
