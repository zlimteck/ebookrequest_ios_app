import UIKit
import AppIntents
import CoreSpotlight
// Not yet audited for Swift concurrency (see the same workaround in `BackgroundRefreshService.swift`
// for `BackgroundTasks`) — without this, the async `UNUserNotificationCenterDelegate` methods below
// fail to compile under strict concurrency with a false-positive Sendable error.
@preconcurrency import UserNotifications

extension Notification.Name {
    static let shortcutAction = Notification.Name("com.ebookrequest.shortcutAction")
    /// Posted by `RootView` after routing a "new request" quick action to the requests tab,
    /// so `RequestListView` can present its own new-request sheet.
    static let presentNewRequest = Notification.Name("com.ebookrequest.presentNewRequest")
    /// Posted once APNs hands back a device token (`object` is the hex-encoded string) —
    /// `SessionManager` listens for this to register it with the server, since `AppDelegate`
    /// has no direct access to the authenticated `APIClient`.
    static let apnsDeviceTokenReceived = Notification.Name("com.ebookrequest.apnsDeviceTokenReceived")
    /// Posted when a Spotlight search result is tapped (`object` is the `ReadingEntry.id`) —
    /// both `RootView` (switches to the Bibliothèque tab) and `ReadingLibraryView` (pushes the
    /// matching entry's detail, once loaded) react to it independently.
    static let openReadingEntry = Notification.Name("com.ebookrequest.openReadingEntry")
    /// Posted when a widget row is tapped (`object` is the `BookRequest.id`) — `RequestListView`
    /// pushes that request's detail once it has it loaded.
    static let openRequest = Notification.Name("com.ebookrequest.openRequest")
    /// Posted when an achievement-unlock push (or its `ebookrequest://achievements` widget-style
    /// URL) is tapped — `ProfileView` pushes its "Succès" screen.
    static let openAchievements = Notification.Name("com.ebookrequest.openAchievements")
    /// Posted when the "Auteurs suivis" widget (`ebookrequest://authors`) is tapped —
    /// `ProfileView` pushes its "Auteurs suivis" screen, same pattern as `.openAchievements`.
    static let openAuthors = Notification.Name("com.ebookrequest.openAuthors")
    /// Posted with a request id (`object`) when a push about a request comment made by a
    /// non-admin user is tapped (`url: "/admin?request=<id>"`) — `ProfileView` opens the admin
    /// sheet and pushes straight to that request's `AdminRequestDetailView`.
    static let openAdminRequest = Notification.Name("com.ebookrequest.openAdminRequest")
    /// Posted with an `ebookrequest://…` URL (`object`) when a push about a specific request is
    /// tapped — `RootView` routes it exactly like a widget tap.
    static let openAppURL = Notification.Name("com.ebookrequest.openAppURL")
    /// Posted by `EbookRequestApp`'s `.commands` (hardware-keyboard menu, iPad + keyboard or Mac
    /// Catalyst) with an `AppSection.rawValue` (`object`) — `RootView` switches `selection` to
    /// match. A plain `NotificationCenter` round trip rather than a direct binding because
    /// `.commands` closures run outside `RootView`'s own view hierarchy.
    static let switchTab = Notification.Name("com.ebookrequest.switchTab")
    /// Posted with a search query (`object`, a plain `String`) when a Handoff activity of type
    /// `HandoffActivityType.search` is continued on another device — `RequestListView` opens its
    /// "Nouvelle demande" sheet pre-filled with it, same mechanism as the search-empty-state CTA.
    static let continueSearchHandoff = Notification.Name("com.ebookrequest.continueSearchHandoff")
    /// Posted with a `BookRequest.id` (`object`) when a Handoff activity of type
    /// `HandoffActivityType.reading` is continued — distinct from `.openRequest` (used by
    /// widget/push/Spotlight taps, which should never auto-launch the reader) because only this
    /// one should. `RequestListView` opens that request's detail and, if the file is already
    /// downloaded locally there, jumps straight into the reader.
    static let continueReadingHandoff = Notification.Name("com.ebookrequest.continueReadingHandoff")
}

enum ShortcutType {
    static let requests = "com.ebookrequest.ios.requests"
    static let newRequest = "com.ebookrequest.ios.newRequest"
    static let notifications = "com.ebookrequest.ios.notifications"
    static let readingLibrary = "com.ebookrequest.ios.readingLibrary"
}

/// NSUserActivity types declared in `NSUserActivityTypes` (Info.plist) for Handoff — continuing
/// either on another of the user's devices signed into the same iCloud account. `.reading`
/// donates the request currently open in `BookReaderView` (continuing it re-opens that request's
/// detail screen via `.openRequest`, not the reader itself directly — the target device needs the
/// book file downloaded locally first, same as opening it normally). `.search` donates whatever
/// query is typed into "Nouvelle demande"'s search step.
enum HandoffActivityType {
    static let reading = "com.ebookrequest.ios.reading"
    static let search = "com.ebookrequest.ios.search"
}

/// Registers the Home Screen long-press quick actions and routes them to the app.
/// Cold launches go through `configurationForConnecting` (the app isn't running yet, so
/// the chosen action is stashed in `UserDefaults` for `RootView` to pick up once it mounts);
/// warm launches go through `SceneDelegate.windowScene(_:performActionFor:)`. Both paths post
/// the same `.shortcutAction` notification so the rest of the app only has one thing to listen to.
final class AppDelegate: NSObject, UIApplicationDelegate {
    static let pendingShortcutDefaultsKey = "pendingShortcutType"
    /// Same cold-launch handoff as `pendingShortcutDefaultsKey`, for a Spotlight tap instead of
    /// a Home Screen quick action — `RootView` isn't mounted yet when `configurationForConnecting`
    /// runs, so the entry id waits here until its own `.task` picks it up.
    static let pendingSpotlightEntryDefaultsKey = "pendingSpotlightEntryId"
    /// Same handoff for a tapped push naming a request, when the app was launched by the tap.
    nonisolated static let pendingPushURLDefaultsKey = "pendingPushRequestURL"
    /// Same cold-launch handoff as the two keys above, for a continued Handoff `NSUserActivity`
    /// (`HandoffActivityType`) — stores `["type": HandoffActivityType.…, "value": …]` since,
    /// unlike the others, two different activity types route to two different notifications.
    static let pendingHandoffDefaultsKey = "pendingHandoffActivity"

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        application.shortcutItems = Self.staticShortcuts
        EbookRequestShortcuts.updateAppShortcutParameters()
        // Must register before the app finishes launching — a `BGTaskScheduler` requirement.
        BackgroundRefreshService.register()
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    /// Hands the APNs device token off to `SessionManager` (see `.apnsDeviceTokenReceived`) —
    /// this delegate has no access to the authenticated `APIClient` needed to actually send it
    /// to the server.
    func application(
        _ application: UIApplication,
        didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
    ) {
        let tokenHex = deviceToken.map { String(format: "%02x", $0) }.joined()
        NotificationCenter.default.post(name: .apnsDeviceTokenReceived, object: tokenHex)
    }

    func application(
        _ application: UIApplication,
        didFailToRegisterForRemoteNotificationsWithError error: Error
    ) {
        print("[Push] Échec d'enregistrement APNs: \(error.localizedDescription)")
    }

    /// Re-arms the next background refresh every time the app leaves the foreground, so
    /// periodic checks keep happening across app sessions (each run also reschedules itself,
    /// but this covers the case where the app is backgrounded without the task ever firing).
    func applicationDidEnterBackground(_ application: UIApplication) {
        BackgroundRefreshService.scheduleNext()
    }

    func application(
        _ application: UIApplication,
        configurationForConnecting connectingSceneSession: UISceneSession,
        options: UIScene.ConnectionOptions
    ) -> UISceneConfiguration {
        if let shortcut = options.shortcutItem {
            UserDefaults.standard.set(shortcut.type, forKey: Self.pendingShortcutDefaultsKey)
        }
        if let activity = options.userActivities.first(where: { $0.activityType == CSSearchableItemActionType }),
           let entryId = activity.userInfo?[CSSearchableItemActivityIdentifier] as? String {
            UserDefaults.standard.set(entryId, forKey: Self.pendingSpotlightEntryDefaultsKey)
        }
        if let activity = options.userActivities.first(where: { $0.activityType == HandoffActivityType.reading || $0.activityType == HandoffActivityType.search }) {
            if activity.activityType == HandoffActivityType.reading, let bookId = activity.userInfo?["bookId"] as? String {
                UserDefaults.standard.set(["type": HandoffActivityType.reading, "value": bookId], forKey: Self.pendingHandoffDefaultsKey)
            } else if activity.activityType == HandoffActivityType.search, let query = activity.userInfo?["query"] as? String {
                UserDefaults.standard.set(["type": HandoffActivityType.search, "value": query], forKey: Self.pendingHandoffDefaultsKey)
            }
        }
        let config = UISceneConfiguration(name: nil, sessionRole: connectingSceneSession.role)
        config.delegateClass = SceneDelegate.self
        return config
    }

    /// Fallback for when the scene delegate doesn't handle the action itself.
    func application(
        _ application: UIApplication,
        performActionFor shortcutItem: UIApplicationShortcutItem,
        completionHandler: @escaping (Bool) -> Void
    ) {
        NotificationCenter.default.post(name: .shortcutAction, object: shortcutItem.type)
        completionHandler(true)
    }

    static let staticShortcuts: [UIApplicationShortcutItem] = [
        UIApplicationShortcutItem(
            type: ShortcutType.newRequest,
            localizedTitle: "Nouvelle demande",
            localizedSubtitle: nil,
            icon: UIApplicationShortcutIcon(systemImageName: "plus.circle")
        ),
        UIApplicationShortcutItem(
            type: ShortcutType.notifications,
            localizedTitle: "Notifications",
            localizedSubtitle: nil,
            icon: UIApplicationShortcutIcon(systemImageName: "bell")
        ),
        UIApplicationShortcutItem(
            type: ShortcutType.readingLibrary,
            localizedTitle: "Bibliothèque",
            localizedSubtitle: nil,
            icon: UIApplicationShortcutIcon(systemImageName: "books.vertical")
        ),
    ]
}

extension AppDelegate: UNUserNotificationCenterDelegate {
    /// `nonisolated` to match the protocol requirement's actual (non-MainActor) isolation —
    /// the async overload otherwise fails to compile under strict concurrency since its
    /// non-`Sendable` UserNotifications parameters would have to cross into this class's
    /// implicit MainActor isolation (see the `@preconcurrency import` above for the same
    /// underlying "framework not yet audited" issue).
    ///
    /// Shows the banner/sound/badge even while the app is in the foreground — the default
    /// behavior would otherwise silently swallow a push that arrives while the app is open.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound, .badge]
    }

    /// Tapping a push (or a local `BackgroundRefreshService` fallback notification) routes to
    /// the same place as the "Notifications" home screen quick action.
    ///
    /// Deliberately the **completion-handler** overload, not `async` — tried `async` first
    /// (wrapping the whole body in `await MainActor.run { ... }`) after a production crash
    /// (TestFlight, v0.1.16: `EXC_CRASH`/`SIGABRT` inside UIKit's own
    /// `_updateStateRestorationArchiveForBackgroundEvent...` right after this method returned,
    /// from tapping a push to cold-launch the app), but the **same crash recurred in v0.1.17**
    /// with that fix shipped. Root cause wasn't where our own body ran: it's the thread Swift's
    /// auto-generated async-to-Objective-C completion thunk uses to signal UIKit that this
    /// delegate call finished, which `await MainActor.run` inside the body has no control over —
    /// that signal can still cross back on a non-main thread during a cold/background launch,
    /// which is exactly what UIKit's internal state-restoration bookkeeping asserts about. The
    /// completion-handler shape predates Swift Concurrency entirely and has no such bridge —
    /// UIKit calls it directly, so there's nothing to race.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping @Sendable () -> Void
    ) {
        Task { @MainActor in
            // The server puts a `url` in every push; completion/cancel pushes carry the request id in
            // it (`?request=<id>`). Anything without one keeps the old behavior: the Notifications tab.
            let url = response.notification.request.content.userInfo["url"] as? String
            if Self.isAdminRequestPushURL(url), let requestId = Self.requestId(fromPushURL: url) {
                let appURL = "ebookrequest://admin-request/\(requestId)"
                UserDefaults.standard.set(appURL, forKey: Self.pendingPushURLDefaultsKey)
                NotificationCenter.default.post(name: .openAppURL, object: appURL)
            } else if let requestId = Self.requestId(fromPushURL: url) {
                let appURL = "ebookrequest://request/\(requestId)"
                UserDefaults.standard.set(appURL, forKey: Self.pendingPushURLDefaultsKey)
                NotificationCenter.default.post(name: .openAppURL, object: appURL)
            } else if Self.isAchievementPushURL(url) {
                let appURL = "ebookrequest://achievements"
                UserDefaults.standard.set(appURL, forKey: Self.pendingPushURLDefaultsKey)
                NotificationCenter.default.post(name: .openAppURL, object: appURL)
            } else {
                NotificationCenter.default.post(name: .shortcutAction, object: ShortcutType.notifications)
            }
            completionHandler()
        }
    }

    nonisolated static func requestId(fromPushURL url: String?) -> String? {
        guard let url,
              let range = url.range(of: #"request=([A-Za-z0-9]{24})"#, options: .regularExpression) else { return nil }
        return String(url[range].dropFirst("request=".count))
    }

    /// An admin-facing comment notification carries `url: "/admin?request=<id>"` (a user commented
    /// on their own request) — distinct from the same-shaped `/dashboard?request=<id>` a
    /// requester gets, since it needs to open the admin request detail, not the user one.
    nonisolated static func isAdminRequestPushURL(_ url: String?) -> Bool {
        guard let url else { return false }
        return url.hasPrefix("/admin")
    }

    /// An achievement-unlocked push carries `url: "/profile?achievement=1"` — the value after
    /// `=` is deliberately ignored (no per-category routing yet, just "open Succès").
    nonisolated static func isAchievementPushURL(_ url: String?) -> Bool {
        guard let url else { return false }
        return url.contains("achievement=")
    }
}

final class SceneDelegate: NSObject, UIWindowSceneDelegate {
    func windowScene(
        _ windowScene: UIWindowScene,
        performActionFor shortcutItem: UIApplicationShortcutItem,
        completionHandler: @escaping (Bool) -> Void
    ) {
        NotificationCenter.default.post(name: .shortcutAction, object: shortcutItem.type)
        completionHandler(true)
    }

    /// Warm-launch path for a Spotlight tap (app already running) — the cold-launch path goes
    /// through `AppDelegate.configurationForConnecting` instead, since this method isn't called
    /// until after a scene already exists. The identifier's `SpotlightIndexer.requestIdentifierPrefix`
    /// tells a request item apart from a (bare-id) reading-entry one — see that constant's doc
    /// comment for why.
    func scene(_ scene: UIScene, continue userActivity: NSUserActivity) {
        switch userActivity.activityType {
        case CSSearchableItemActionType:
            guard let itemId = userActivity.userInfo?[CSSearchableItemActivityIdentifier] as? String else { return }
            if itemId.hasPrefix(SpotlightIndexer.requestIdentifierPrefix) {
                let requestId = String(itemId.dropFirst(SpotlightIndexer.requestIdentifierPrefix.count))
                NotificationCenter.default.post(name: .openRequest, object: requestId)
            } else {
                NotificationCenter.default.post(name: .openReadingEntry, object: itemId)
            }
        case HandoffActivityType.reading:
            guard let bookId = userActivity.userInfo?["bookId"] as? String else { return }
            NotificationCenter.default.post(name: .continueReadingHandoff, object: bookId)
        case HandoffActivityType.search:
            guard let query = userActivity.userInfo?["query"] as? String else { return }
            NotificationCenter.default.post(name: .continueSearchHandoff, object: query)
        default:
            break
        }
    }
}
