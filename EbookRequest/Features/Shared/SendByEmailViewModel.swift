import Foundation
import Observation

@MainActor
@Observable
final class SendByEmailViewModel {
    enum Target: Hashable {
        case ownEmail
        case other
    }

    var target: Target = .ownEmail
    var customEmail = ""
    var isSending = false
    var isSent = false
    var errorMessage: String?

    private let requestId: String
    private let service: RequestsService

    init(requestId: String, client: APIClient) {
        self.requestId = requestId
        self.service = RequestsService(client: client)
    }

    private func isValidEmail(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.contains("@") && trimmed.contains(".")
    }

    var canSend: Bool {
        !isSending && (target == .ownEmail || isValidEmail(customEmail))
    }

    func send() async {
        guard canSend else { return }
        isSending = true
        errorMessage = nil
        defer { isSending = false }
        do {
            switch target {
            case .ownEmail:
                try await service.sendByEmail(id: requestId, useOwnEmail: true)
            case .other:
                try await service.sendByEmail(id: requestId, email: customEmail.trimmingCharacters(in: .whitespacesAndNewlines))
            }
            isSent = true
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
