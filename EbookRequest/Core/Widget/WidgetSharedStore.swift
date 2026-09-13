import Foundation

/// Shared `UserDefaults` suite backing the App Group both the app and
/// `EbookRequestWidgetExtension` are members of — only exists (has entries) on the Full build,
/// since that's the only target with the App Group entitlement and an actual widget extension
/// bundled. Resolves to `.standard` when the suite isn't accessible (Lite build), which simply
/// means nothing ever reads it back — harmless.
enum WidgetSharedStore {
    static let appGroupID = "group.com.ebookrequest.ios"

    static var defaults: UserDefaults {
        UserDefaults(suiteName: appGroupID) ?? .standard
    }

    private static let snapshotKey = "widgetSnapshot"

    static func save(_ snapshot: WidgetSnapshot) {
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        defaults.set(data, forKey: snapshotKey)
    }

    static func loadSnapshot() -> WidgetSnapshot? {
        guard let data = defaults.data(forKey: snapshotKey) else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
    }
}
