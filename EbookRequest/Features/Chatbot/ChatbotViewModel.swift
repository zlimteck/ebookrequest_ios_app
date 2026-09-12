import Foundation
import Observation

@MainActor
@Observable
final class ChatbotViewModel {
    var messages: [ChatMessage] = []
    var draft = ""
    var isAvailable = false
    var unavailableReason: String?
    var remaining: Int?
    var limit: Int?
    var isLoadingStatus = false
    var isSending = false
    var errorMessage: String?

    private let service: ChatbotService

    init(client: APIClient) {
        self.service = ChatbotService(client: client)
    }

    func loadStatus() async {
        isLoadingStatus = true
        errorMessage = nil
        defer { isLoadingStatus = false }
        do {
            let status = try await service.status()
            isAvailable = status.available
            unavailableReason = status.reason
            remaining = status.remaining
            limit = status.limit
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func send() async {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !isSending else { return }
        messages.append(ChatMessage(role: .user, content: text))
        draft = ""
        isSending = true
        errorMessage = nil
        defer { isSending = false }
        do {
            let (reply, newRemaining) = try await service.send(messages)
            messages.append(ChatMessage(role: .assistant, content: reply))
            if let newRemaining {
                remaining = newRemaining
            }
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
