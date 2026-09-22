import Foundation

/// Stores the relay's URL alongside its `ADMIN_SECRET` — the URL isn't sensitive on its own, but
/// keeping both together in the Keychain (rather than splitting URL into `UserDefaults`) means
/// one saved/cleared pair, not two things that could drift out of sync. A bearer credential for
/// a third-party host (the relay, not this instance's own server), never `UserDefaults`.
struct RelayAdminCredentialsStore {
    struct Credentials {
        let url: String
        let secret: String
    }

    private let keychain = KeychainStore()
    private let service = "com.ebookrequest.ios.relayAdmin"
    private let urlAccount = "url"
    private let secretAccount = "secret"

    func load() -> Credentials? {
        guard let secretData = keychain.read(service: service, account: secretAccount),
              let secret = String(data: secretData, encoding: .utf8), !secret.isEmpty else { return nil }
        let url = keychain.read(service: service, account: urlAccount).flatMap { String(data: $0, encoding: .utf8) } ?? ""
        return Credentials(url: url, secret: secret)
    }

    func save(url: String, secret: String) throws {
        if let data = url.data(using: .utf8) {
            try keychain.save(data, service: service, account: urlAccount)
        }
        if let data = secret.data(using: .utf8) {
            try keychain.save(data, service: service, account: secretAccount)
        }
    }

    func clear() throws {
        try keychain.delete(service: service, account: urlAccount)
        try keychain.delete(service: service, account: secretAccount)
    }
}
