import UIKit
import AppIntents

extension Notification.Name {
    static let shortcutAction = Notification.Name("com.ebookrequest.shortcutAction")
    /// Posted by `RootView` after routing a "new request" quick action to the requests tab,
    /// so `RequestListView` can present its own new-request sheet.
    static let presentNewRequest = Notification.Name("com.ebookrequest.presentNewRequest")
}

enum ShortcutType {
    static let requests = "com.ebookrequest.ios.requests"
    static let newRequest = "com.ebookrequest.ios.newRequest"
    static let notifications = "com.ebookrequest.ios.notifications"
    static let readingLibrary = "com.ebookrequest.ios.readingLibrary"
}

/// Registers the Home Screen long-press quick actions and routes them to the app.
/// Cold launches go through `configurationForConnecting` (the app isn't running yet, so
/// the chosen action is stashed in `UserDefaults` for `RootView` to pick up once it mounts);
/// warm launches go through `SceneDelegate.windowScene(_:performActionFor:)`. Both paths post
/// the same `.shortcutAction` notification so the rest of the app only has one thing to listen to.
final class AppDelegate: NSObject, UIApplicationDelegate {
    static let pendingShortcutDefaultsKey = "pendingShortcutType"

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        application.shortcutItems = Self.staticShortcuts
        EbookRequestShortcuts.updateAppShortcutParameters()
        // Must register before the app finishes launching — a `BGTaskScheduler` requirement.
        BackgroundRefreshService.register()
        return true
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

final class SceneDelegate: NSObject, UIWindowSceneDelegate {
    func windowScene(
        _ windowScene: UIWindowScene,
        performActionFor shortcutItem: UIApplicationShortcutItem,
        completionHandler: @escaping (Bool) -> Void
    ) {
        NotificationCenter.default.post(name: .shortcutAction, object: shortcutItem.type)
        completionHandler(true)
    }
}
