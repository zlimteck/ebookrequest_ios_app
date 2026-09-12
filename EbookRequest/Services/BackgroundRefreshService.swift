import Foundation
// `BackgroundTasks` isn't yet audited for Swift concurrency, so `BGAppRefreshTask` shows up
// as non-Sendable even though Apple documents `setTaskCompleted(success:)` as safe to call
// from any thread — `@preconcurrency` suppresses the resulting false-positive data-race
// warning where we capture the task across the `Task { ... }` closure below.
@preconcurrency import BackgroundTasks
import UserNotifications

/// Pseudo-push via periodic background refresh — there's no APNs integration (that needs a
/// paid Apple Developer account, which would break sideloading the IPA for members without
/// one), so this is the closest approximation reachable on a free account: iOS itself decides
/// when to actually run this (rarely more often than every 15-30 min, sometimes much less,
/// and never while force-quit), so it's best-effort, not real-time.
enum BackgroundRefreshService {
    static let taskIdentifier = "com.ebookrequest.ios.refresh"
    private static let lastUnseenIDsDefaultsKey = "backgroundRefreshLastUnseenIDs"

    /// Must be called synchronously during `application(_:didFinishLaunchingWithOptions:)`,
    /// before the app finishes launching (a `BGTaskScheduler` requirement).
    static func register() {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: taskIdentifier, using: nil) { task in
            guard let refreshTask = task as? BGAppRefreshTask else {
                task.setTaskCompleted(success: false)
                return
            }
            handle(refreshTask)
        }
    }

    static func scheduleNext() {
        let request = BGAppRefreshTaskRequest(identifier: taskIdentifier)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 15 * 60)
        try? BGTaskScheduler.shared.submit(request)
    }

    static func cancelScheduled() {
        BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: taskIdentifier)
    }

    private static func handle(_ task: BGAppRefreshTask) {
        // Always reschedule immediately so future checks keep happening regardless of
        // whether this run succeeds, fails, or gets cut off by `expirationHandler`.
        scheduleNext()

        let checkTask = Task {
            await performCheck()
            task.setTaskCompleted(success: true)
        }
        task.expirationHandler = {
            checkTask.cancel()
        }
    }

    private static func performCheck() async {
        guard let credentials = CredentialsStore().load() else { return }
        let client = APIClient()
        await client.configure(baseURL: credentials.serverURL, accessToken: credentials.accessToken)

        guard let items = try? await NotificationsService(client: client).history() else { return }
        let unseenIDs = Set(items.filter { !$0.seen }.map(\.id))

        let defaults = UserDefaults.standard
        let previousIDs = Set(defaults.stringArray(forKey: lastUnseenIDsDefaultsKey) ?? [])
        let newIDs = unseenIDs.subtracting(previousIDs)
        defaults.set(Array(unseenIDs), forKey: lastUnseenIDsDefaultsKey)

        guard !newIDs.isEmpty else { return }
        let newItems = items.filter { newIDs.contains($0.id) }
        await notify(about: newItems)
    }

    private static func notify(about items: [NotificationItem]) async {
        let content = UNMutableNotificationContent()
        if items.count == 1, let item = items.first {
            content.title = item.title
            content.body = item.subtitle
        } else {
            content.title = "Nouvelles notifications"
            content.body = "\(items.count) nouvelles notifications sur EbookRequest."
        }
        content.sound = .default
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        try? await UNUserNotificationCenter.current().add(request)
    }
}
