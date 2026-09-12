import Foundation
import Observation

@MainActor
@Observable
final class InvitationsViewModel {
    enum Tab: String, CaseIterable, Identifiable {
        case email = "Par email"
        case codes = "Codes"
        var id: String { rawValue }
    }

    var selectedTab: Tab = .email
    var invitations: [Invitation] = []
    var codes: [InvitationCode] = []
    var newEmail = ""
    var newCodeMaxUses = "5"
    var newCodeExpiresInDays = "7"
    var isLoading = false
    var isSubmitting = false
    var errorMessage: String?

    private let service: InvitationsService

    init(client: APIClient) {
        self.service = InvitationsService(client: client)
    }

    func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            switch selectedTab {
            case .email:
                invitations = try await service.list()
            case .codes:
                codes = try await service.listCodes()
            }
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func sendInvitation() async {
        let trimmed = newEmail.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        isSubmitting = true
        errorMessage = nil
        defer { isSubmitting = false }
        do {
            let invitation = try await service.invite(email: trimmed)
            invitations.insert(invitation, at: 0)
            newEmail = ""
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func resend(_ invitation: Invitation) async {
        do {
            try await service.resend(id: invitation.id)
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func cancel(_ invitation: Invitation) async {
        do {
            try await service.cancel(id: invitation.id)
            invitations.removeAll { $0.id == invitation.id }
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func createCode() async {
        isSubmitting = true
        errorMessage = nil
        defer { isSubmitting = false }
        do {
            let code = try await service.createCode(
                maxUses: Int(newCodeMaxUses) ?? 1,
                expiresInDays: Int(newCodeExpiresInDays)
            )
            codes.insert(code, at: 0)
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func toggleCode(_ code: InvitationCode) async {
        do {
            let isActive = try await service.toggleCode(id: code.id)
            if let index = codes.firstIndex(where: { $0.id == code.id }) {
                codes[index].isActive = isActive
            }
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func deleteCode(_ code: InvitationCode) async {
        do {
            try await service.deleteCode(id: code.id)
            codes.removeAll { $0.id == code.id }
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
