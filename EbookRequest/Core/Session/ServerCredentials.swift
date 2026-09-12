import Foundation

struct ServerCredentials: Codable, Equatable {
    let serverURL: URL
    let accessToken: String
}

/// Persists `ServerCredentials` in the Keychain (never in `UserDefaults`).
struct CredentialsStore {
    private let keychain = KeychainStore()
    private let service = "com.ebookrequest.ios.credentials"
    private let account = "primary"

    func load() -> ServerCredentials? {
        guard let data = keychain.read(service: service, account: account) else { return nil }
        return try? JSONDecoder().decode(ServerCredentials.self, from: data)
    }

    func save(_ credentials: ServerCredentials) throws {
        let data = try JSONEncoder().encode(credentials)
        try keychain.save(data, service: service, account: account)
    }

    func clear() throws {
        try keychain.delete(service: service, account: account)
    }
}
