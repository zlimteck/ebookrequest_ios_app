import Foundation

/// Identifies the app to the server so session dashboards can show something more useful than
/// "Unknown/Unknown" for requests that aren't from a browser (the default `URLSession` UA
/// doesn't match any browser/OS pattern a server-side user-agent parser recognizes).
/// `ProcessInfo` (not `UIDevice`, which is main-actor-isolated as of iOS 26) keeps this safe to
/// read from any isolation context.
let appUserAgent: String = {
    let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
    let osVersion = ProcessInfo.processInfo.operatingSystemVersionString
    return "EbookRequest-iOS/\(version) (\(osVersion))"
}()
