import Foundation

/// Resolves the App Group identifier actually granted to the running process, instead of
/// hardcoding `"group.com.ebookrequest.ios"` — needed for the same reason as `KeychainTeamID`
/// (see that file's doc comment): the app ships unsigned and is resigned client-side by each
/// installer's own AltStore/SideStore/Feather identity. Unlike the Keychain team-ID prefix,
/// which only ever changes its *prefix*, some resigning tools (confirmed: SideStore, via its
/// `SideSign` library) rewrite the App Group identifier itself to avoid colliding with another
/// app already registered under the same group on that installer's account — e.g.
/// `group.com.ebookrequest.ios` becomes `group.com.ebookrequest.ios.<TEAMID>`. A hardcoded
/// literal then points at a container the app was never actually granted, while the widget and
/// share extension (reading/writing a *different*, non-shared sandbox under the same nominal
/// name) silently see nothing — no crash, no error, just an empty widget.
///
/// An earlier version of this file read the `com.apple.security.application-groups` entitlement
/// directly via `SecTaskCreateFromSelf`/`SecTaskCopyValueForEntitlement` — real public
/// Security.framework APIs, but App Store Connect's binary validation flags their underlying
/// symbols (`_SecTaskCreateFromSelf`, `_SecTaskCopyValueForEntitlement`) as "non-public", which
/// blocks TestFlight distribution outright. Reading the entitlement directly isn't viable here,
/// so instead this *probes* candidate container identifiers with
/// `FileManager.containerURL(forSecurityApplicationGroupIdentifier:)` — a fully public API that
/// returns `nil` when the app isn't actually entitled to that exact identifier. Since the only
/// rename pattern seen in practice appends the resigning team's own ID as a suffix, the probe
/// tries the plain identifier first (covers TestFlight and any resigner that didn't rename it),
/// then that exact suffix pattern using the team ID `KeychainTeamID` already resolves.
enum AppGroupID {
    private static let base = "group.com.ebookrequest.ios"

    static let current: String = resolve()

    private static func resolve() -> String {
        let fileManager = FileManager.default
        if fileManager.containerURL(forSecurityApplicationGroupIdentifier: base) != nil {
            return base
        }
        if let teamID = KeychainTeamID.current {
            let suffixed = "\(base).\(teamID)"
            if fileManager.containerURL(forSecurityApplicationGroupIdentifier: suffixed) != nil {
                return suffixed
            }
        }
        return base
    }
}
