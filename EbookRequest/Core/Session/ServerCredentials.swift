import Foundation

struct ServerCredentials: Codable, Equatable {
    let serverURL: URL
    let accessToken: String
}

/// Persists `ServerCredentials` in the Keychain (never in `UserDefaults`).
///
/// Stored under the shared `group.com.ebookrequest.ios` access group (same App Group used by the
/// widget) so the Share Extension can read the token too — the app-only access group used before
/// (`com.ebookrequest.ios.full`, the entitlement default whenever no explicit group is passed)
/// still holds already-saved sessions, so `load()` migrates one item over on first read rather
/// than dropping everyone's session when this shipped.
struct CredentialsStore {
    private let keychain = KeychainStore()
    private let service = "com.ebookrequest.ios.credentials"
    private let account = "primary"

    // Keychain access group values must include the team-ID prefix at runtime (unlike the
    // `$(AppIdentifierPrefix)`-prefixed entries in the .entitlements file, resolved at build
    // time) — `N5X9SZ4Q5B` is this project's fixed `DEVELOPMENT_TEAM` (see `project.yml`).
    private let sharedAccessGroup = "N5X9SZ4Q5B.group.com.ebookrequest.ios"
    private let legacyAccessGroup = "N5X9SZ4Q5B.com.ebookrequest.ios.full"

    func load() -> ServerCredentials? {
        if let data = keychain.read(service: service, account: account, accessGroup: sharedAccessGroup),
           let credentials = try? JSONDecoder().decode(ServerCredentials.self, from: data) {
            return credentials
        }
        guard let legacyData = keychain.read(service: service, account: account, accessGroup: legacyAccessGroup),
              let credentials = try? JSONDecoder().decode(ServerCredentials.self, from: legacyData) else {
            return nil
        }
        try? save(credentials)
        try? keychain.delete(service: service, account: account, accessGroup: legacyAccessGroup)
        return credentials
    }

    func save(_ credentials: ServerCredentials) throws {
        let data = try JSONEncoder().encode(credentials)
        try keychain.save(data, service: service, account: account, accessGroup: sharedAccessGroup)
    }

    func clear() throws {
        try keychain.delete(service: service, account: account, accessGroup: sharedAccessGroup)
        try? keychain.delete(service: service, account: account, accessGroup: legacyAccessGroup)
    }
}
