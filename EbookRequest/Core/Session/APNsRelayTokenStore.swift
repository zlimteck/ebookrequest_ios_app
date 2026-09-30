import Foundation

/// Holds the real, plaintext relay token this instance received from `POST /register-request`.
/// The app's own server masks `relayToken` once saved (same `hasX`-flag pattern as every other
/// secret in `ConnectorConfig`), so `ConnectorsViewModel.apnsRelayToken` becomes unusable for
/// calling the relay directly after any `saveAPNs()` round-trip. This store keeps the one copy
/// that stays real, scoped to this instance's own server (keyed by its host).
struct APNsRelayTokenStore {
    private let keychain = KeychainStore()
    private let service = "com.ebookrequest.ios.relayToken"

    func load(instanceId: String) -> String? {
        keychain.read(service: service, account: instanceId).flatMap { String(data: $0, encoding: .utf8) }
    }

    func save(_ token: String, instanceId: String) throws {
        guard let data = token.data(using: .utf8) else { return }
        try keychain.save(data, service: service, account: instanceId)
    }

    func delete(instanceId: String) {
        try? keychain.delete(service: service, account: instanceId)
    }
}
