import Foundation

/// Shared `UserDefaults` suite backing the App Group both the app and
/// `EbookRequestWidgetExtension` are members of — only exists (has entries) on the Full build,
/// since that's the only target with the App Group entitlement and an actual widget extension
/// bundled. Resolves to `.standard` when the suite isn't accessible (Lite build), which simply
/// means nothing ever reads it back — harmless.
enum WidgetSharedStore {
    /// Resolved at runtime instead of hardcoded — see `AppGroupID`'s doc comment for why (some
    /// resigning tools rename the App Group identifier itself per install).
    static var appGroupID: String { AppGroupID.current }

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

/// Cover thumbnails for the widget, kept as files in the App Group container (too big for the
/// `UserDefaults` snapshot). Written by the app, read by the widget extension.
enum WidgetCoverStore {
    static var directory: URL? {
        guard let base = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: WidgetSharedStore.appGroupID) else { return nil }
        let directory = base.appendingPathComponent("WidgetCovers", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    static func imageData(filename: String) -> Data? {
        guard let url = directory?.appendingPathComponent(filename) else { return nil }
        return try? Data(contentsOf: url)
    }
}
