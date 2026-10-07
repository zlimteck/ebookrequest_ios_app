import Foundation
import Security

// `SecTaskCreateFromSelf`/`SecTaskCopyValueForEntitlement` are real, public Security.framework
// APIs (declared in `<Security/SecTask.h>`) but aren't bridged into Swift's `Security` module
// overlay, so the compiler can't see them without an explicit `@_silgen_name` declaration
// matching the C symbol — standard workaround for this specific gap, not an undocumented/private
// API (unlike true SPI, this one ships in the public SDK header).
@_silgen_name("SecTaskCreateFromSelf")
private func SecTaskCreateFromSelf(_ allocator: CFAllocator?) -> AnyObject?

@_silgen_name("SecTaskCopyValueForEntitlement")
private func SecTaskCopyValueForEntitlement(_ task: AnyObject, _ entitlement: CFString, _ error: UnsafeMutablePointer<Unmanaged<CFError>?>?) -> AnyObject?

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
/// name) silently see nothing — no crash, no error, just an empty widget. Reading the
/// `com.apple.security.application-groups` entitlement directly off the running binary (rather
/// than assuming its value) sidesteps the whole class of rename.
enum AppGroupID {
    /// Falls back to the literal only if the entitlement can't be read at all (e.g. a sandbox
    /// that blocks `SecTaskCopyValueForEntitlement`) — never regresses the existing behavior.
    static let current: String = resolve() ?? "group.com.ebookrequest.ios"

    private static func resolve() -> String? {
        guard let task = SecTaskCreateFromSelf(nil) else { return nil }
        guard let value = SecTaskCopyValueForEntitlement(
            task, "com.apple.security.application-groups" as CFString, nil
        ) else { return nil }
        guard let groups = value as? [String] else { return nil }
        // Prefer an entry that still recognizably matches our own group (handles both the
        // unmodified name and a renamed variant like `group.com.ebookrequest.ios.<TEAMID>`);
        // fall back to the first group at all if nothing matches, rather than giving up.
        return groups.first { $0.hasPrefix("group.com.ebookrequest.ios") } ?? groups.first
    }
}
