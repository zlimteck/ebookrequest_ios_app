import Foundation

/// Domains the Full build can use Face ID / passkey login+creation with. iOS only allows a
/// WebAuthn relying-party ID that is both listed here AND declared in the app's Associated
/// Domains entitlement (`EbookRequestFull.entitlements`, via `project.yml`'s
/// `com.apple.developer.associated-domains`) — a fixed list baked in at build time, not
/// something a user can add themselves by typing a URL. See [[project-apple-capability-constraints]].
///
/// To add support for another user's own instance:
/// 1. They host `apple-app-site-association` on their domain (see the prompt used for
///    `app.ebookrequest.fr` — same JSON shape, their own Team ID/bundle ID).
/// 2. Add `webcredentials:<their-domain>` to `com.apple.developer.associated-domains` in
///    `EbookRequestFull`'s entitlements block in `project.yml`.
/// 3. Add the domain string here.
/// 4. `xcodegen generate`, rebuild, re-upload to TestFlight.
enum PasskeyAllowedDomains {
    static let all: Set<String> = [
        "app.ebookrequest.fr",
        "ebooks.cgus.ovh",
    ]

    /// The relying-party ID to use for a given server URL, or `nil` if that domain isn't
    /// configured for passkey (classic token login still works regardless).
    static func relyingPartyIdentifier(for serverURL: URL) -> String? {
        guard let host = serverURL.host, all.contains(host) else { return nil }
        return host
    }
}
