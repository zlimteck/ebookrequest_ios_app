import Foundation
import Observation

@MainActor
@Observable
final class SessionManager {
    enum State: Equatable {
        case unknown
        case connected(User)
        case disconnected
    }

    private(set) var state: State = .unknown
    private(set) var lastError: String?
    private(set) var unseenNotificationsCount = 0

    let apiClient: APIClient
    private let credentialsStore: CredentialsStore
    private let authService: AuthService
    private let userService: UserService
    private let notificationsService: NotificationsService

    var currentUser: User? {
        if case .connected(let user) = state { return user }
        return nil
    }

    init(apiClient: APIClient = APIClient(), credentialsStore: CredentialsStore = CredentialsStore()) {
        self.apiClient = apiClient
        self.credentialsStore = credentialsStore
        self.authService = AuthService(client: apiClient)
        self.userService = UserService(client: apiClient)
        self.notificationsService = NotificationsService(client: apiClient)

        Task { [weak self] in
            await apiClient.setUnauthorizedHandler { [weak self] in
                Task { @MainActor [weak self] in self?.handleUnauthorized() }
            }
        }
    }

    /// Attempts to restore a previously saved session on launch.
    func restoreSession() async {
        guard let credentials = credentialsStore.load() else {
            state = .disconnected
            return
        }
        await apiClient.configure(baseURL: credentials.serverURL, accessToken: credentials.accessToken)
        do {
            let user = try await authService.checkToken()
            state = .connected(user)
            await refreshUnseenNotificationsCount()
        } catch {
            state = .disconnected
            try? credentialsStore.clear()
            await apiClient.clearConfiguration()
        }
    }

    /// Validates a server URL + access token pair, then persists it on success.
    @discardableResult
    func connect(serverURL: URL, accessToken: String) async throws -> User {
        lastError = nil
        await apiClient.configure(baseURL: serverURL, accessToken: accessToken)
        do {
            let user = try await authService.checkToken()
            try credentialsStore.save(ServerCredentials(serverURL: serverURL, accessToken: accessToken))
            state = .connected(user)
            await refreshUnseenNotificationsCount()
            return user
        } catch {
            await apiClient.clearConfiguration()
            throw error
        }
    }

    func refreshCurrentUser() async {
        guard case .connected = state else { return }
        if let user = try? await userService.me() {
            state = .connected(user)
        }
    }

    func logout() async {
        try? credentialsStore.clear()
        await apiClient.clearConfiguration()
        state = .disconnected
        unseenNotificationsCount = 0
    }

    func refreshUnseenNotificationsCount() async {
        guard case .connected = state else { return }
        unseenNotificationsCount = (try? await notificationsService.unseenCount()) ?? unseenNotificationsCount
    }

    private func handleUnauthorized() {
        guard case .connected = state else { return }
        lastError = "Votre session a expiré, veuillez vous reconnecter."
        try? credentialsStore.clear()
        Task { await apiClient.clearConfiguration() }
        state = .disconnected
    }
}
