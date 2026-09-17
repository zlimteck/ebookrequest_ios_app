import Foundation
import Observation
import UserNotifications
import UIKit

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
    private let pushService: PushService
    private static let apnsDeviceTokenDefaultsKey = "apnsDeviceTokenHex"
    private var apnsTokenObserver: NSObjectProtocol?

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
        self.pushService = PushService(client: apiClient)

        Task { [weak self] in
            await apiClient.setUnauthorizedHandler { [weak self] in
                Task { @MainActor [weak self] in self?.handleUnauthorized() }
            }
        }

        apnsTokenObserver = NotificationCenter.default.addObserver(
            forName: .apnsDeviceTokenReceived, object: nil, queue: .main
        ) { [weak self] notification in
            guard let tokenHex = notification.object as? String else { return }
            Task { @MainActor [weak self] in await self?.registerDeviceToken(tokenHex) }
        }
    }

    // MARK: Push notifications (APNs)
    //
    // The device token itself is delivered to `AppDelegate` (see `.apnsDeviceTokenReceived`)
    // since that's the only place iOS hands it to — `SessionManager` owns the authenticated
    // `APIClient` needed to actually register it with the server, so it bridges the two.

    /// Requests notification authorization if not already decided, then asks iOS for a device
    /// token — called after a successful login/session-restore when push is enabled, and from
    /// the Settings toggle when the user turns it on.
    ///
    /// Checks the server's `/api/push/apns-status` first: most self-hosted instances won't have
    /// `APNS_KEY_P8` configured (it's a private key tied to this app's one Apple Developer
    /// account, not something every self-hoster can generate independently the way a VAPID
    /// keypair is — see the memory on this). Without this check, every user on every instance
    /// would get the system permission prompt for a feature that, for most of them, can never
    /// actually deliver anything — treats any failure to check (older server, network hiccup)
    /// as "not configured" rather than risk prompting when unsure.
    func requestPushAuthorizationIfNeeded() async {
        guard (try? await pushService.isServerConfigured()) == true else { return }

        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .notDetermined:
            let granted = (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
            guard granted else { return }
        case .authorized, .provisional:
            break
        default:
            return
        }
        UIApplication.shared.registerForRemoteNotifications()
    }

    /// Unregisters the current device's token server-side — called when the user turns the
    /// Settings toggle off. The token itself is kept in `UserDefaults` (it doesn't change per
    /// login) so it can be re-registered without waiting on a fresh APNs round-trip.
    func disableRemotePush() async {
        guard let tokenHex = UserDefaults.standard.string(forKey: Self.apnsDeviceTokenDefaultsKey) else { return }
        try? await pushService.unregister(deviceToken: tokenHex)
    }

    private func registerDeviceToken(_ tokenHex: String) async {
        UserDefaults.standard.set(tokenHex, forKey: Self.apnsDeviceTokenDefaultsKey)
        guard case .connected = state else { return }
        try? await pushService.register(deviceToken: tokenHex)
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
            if user.notificationPreferences?.push.enabled != false {
                await requestPushAuthorizationIfNeeded()
            }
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
            if user.notificationPreferences?.push.enabled != false {
                await requestPushAuthorizationIfNeeded()
            }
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
        // Unregister the device token while the access token is still valid — once
        // `clearConfiguration()` runs below, the server would reject the request as
        // unauthorized and this device would keep receiving push meant for a logged-out user.
        await disableRemotePush()
        try? credentialsStore.clear()
        await apiClient.clearConfiguration()
        // Defensive cleanup for installs that already picked up a stray cookie before
        // `APIClient` started disabling cookies/caching entirely on its `URLSession` — without
        // this, a JWT cookie set by an unrelated flow (Passkey's `authenticate-verify`, which
        // sets one alongside its token) would silently keep authenticating every future request
        // as whoever that cookie belongs to, since server-side `requireAuth` prefers a cookie
        // over the `Authorization` header when both are present. See `APIClient.init`.
        if let cookies = HTTPCookieStorage.shared.cookies {
            for cookie in cookies { HTTPCookieStorage.shared.deleteCookie(cookie) }
        }
        URLCache.shared.removeAllCachedResponses()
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
