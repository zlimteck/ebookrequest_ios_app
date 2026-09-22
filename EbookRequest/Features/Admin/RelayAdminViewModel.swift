import Foundation
import Observation

@MainActor
@Observable
final class RelayAdminViewModel {
    var relayURL: String
    var adminSecret: String
    var hasSavedCredentials: Bool
    var pending: [RelayPendingRequest] = []
    var active: [RelayActiveInstance] = []
    var isLoading = false
    var actioningId: String?
    var errorMessage: String?

    private let credentialsStore = RelayAdminCredentialsStore()

    init() {
        let saved = credentialsStore.load()
        self.relayURL = saved?.url ?? ""
        self.adminSecret = saved?.secret ?? ""
        self.hasSavedCredentials = saved != nil
    }

    private var service: APNsRelayAdminService {
        APNsRelayAdminService(relayURL: relayURL, adminSecret: adminSecret)
    }

    func saveCredentials() {
        try? credentialsStore.save(url: relayURL, secret: adminSecret)
        hasSavedCredentials = true
    }

    func load() async {
        guard !adminSecret.isEmpty, !relayURL.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            async let pendingTask = service.pendingRequests()
            async let activeTask = service.activeInstances()
            pending = try await pendingTask
            active = try await activeTask
        } catch let error as APNsRelayError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func approve(_ request: RelayPendingRequest) async {
        await act(on: request.instanceId) { try await service.approve(instanceId: request.instanceId) }
    }

    func reject(_ request: RelayPendingRequest) async {
        await act(on: request.instanceId) { try await service.reject(instanceId: request.instanceId) }
    }

    private func act(on instanceId: String, _ operation: () async throws -> Void) async {
        actioningId = instanceId
        errorMessage = nil
        defer { actioningId = nil }
        do {
            try await operation()
            await load()
        } catch let error as APNsRelayError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
