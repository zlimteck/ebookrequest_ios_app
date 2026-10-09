import Foundation

struct ConnectorsService {
    let client: APIClient

    private struct NextScanResponse: Decodable { let nextScanAt: Date? }
    private struct TestResponse: Decodable { let success: Bool; let message: String? }
    private struct PingResponse: Decodable { let ok: Bool }
    private struct SuccessResponse: Decodable { let success: Bool }
    private struct PingVersionResponse: Decodable { let ok: Bool; let version: String? }
    private struct IndexersResponse: Decodable { let indexers: [ProwlarrIndexer] }
    private struct IndexerCategoriesResponse: Decodable { let selectedCategories: [Int]; let searchEnabled: Bool? }
    private struct DownloadClientsResponse: Decodable { let downloadClients: [ProwlarrDownloadClient] }

    // MARK: Valentine

    func valentineConfig() async throws -> ValentineConnectorConfig {
        try await client.send(APIEndpoint(path: "/api/connectors/valentine"))
    }

    @discardableResult
    func updateValentine(_ config: ValentineConnectorConfig) async throws -> ValentineConnectorConfig {
        let endpoint = try APIEndpoint.json("/api/connectors/valentine", method: .put, body: config, encoder: await client.jsonEncoder)
        return try await client.send(endpoint)
    }

    func testValentine(username: String, password: String) async throws -> String {
        struct Payload: Encodable { let username: String; let password: String }
        let endpoint = try APIEndpoint.json(
            "/api/connectors/valentine/test", method: .post, body: Payload(username: username, password: password),
            encoder: await client.jsonEncoder
        )
        let response: TestResponse = try await client.send(endpoint)
        return response.message ?? "Connexion réussie."
    }

    func valentineNextScan() async throws -> Date? {
        let response: NextScanResponse = try await client.send(APIEndpoint(path: "/api/connectors/valentine/next-scan"))
        return response.nextScanAt
    }

    // MARK: Anna's Archive

    func annasArchiveConfig() async throws -> AnnasArchiveConfig {
        try await client.send(APIEndpoint(path: "/api/connectors/annasarchive"))
    }

    func updateAnnasArchive(_ config: AnnasArchiveConfig) async throws {
        let endpoint = try APIEndpoint.json("/api/connectors/annasarchive", method: .put, body: config, encoder: await client.jsonEncoder)
        try await client.send(endpoint)
    }

    func pingAnnasArchive() async throws -> Bool {
        let response: PingResponse = try await client.send(APIEndpoint(path: "/api/connectors/annasarchive/ping"))
        return response.ok
    }

    // MARK: LibGen / Fourtoutici — same shape, same three endpoints each

    func libgenConfig() async throws -> SimpleConnectorConfig {
        try await client.send(APIEndpoint(path: "/api/connectors/libgen"))
    }

    func updateLibgen(_ config: SimpleConnectorConfig) async throws {
        let endpoint = try APIEndpoint.json("/api/connectors/libgen", method: .put, body: config, encoder: await client.jsonEncoder)
        try await client.send(endpoint)
    }

    func pingLibgen() async throws -> Bool {
        let response: PingResponse = try await client.send(APIEndpoint(path: "/api/connectors/libgen/ping"))
        return response.ok
    }

    func fourtouticiConfig() async throws -> SimpleConnectorConfig {
        try await client.send(APIEndpoint(path: "/api/connectors/fourtoutici"))
    }

    func updateFourtoutici(_ config: SimpleConnectorConfig) async throws {
        let endpoint = try APIEndpoint.json("/api/connectors/fourtoutici", method: .put, body: config, encoder: await client.jsonEncoder)
        try await client.send(endpoint)
    }

    func pingFourtoutici() async throws -> Bool {
        let response: PingResponse = try await client.send(APIEndpoint(path: "/api/connectors/fourtoutici/ping"))
        return response.ok
    }

    // MARK: Ultim-Zone — search-only (no download), two separately-masked session secrets

    func ultimZoneConfig() async throws -> UltimZoneConnectorConfig {
        try await client.send(APIEndpoint(path: "/api/connectors/ultimzone"))
    }

    func updateUltimZone(_ config: UltimZoneConnectorConfig) async throws {
        let endpoint = try APIEndpoint.json("/api/connectors/ultimzone", method: .put, body: config, encoder: await client.jsonEncoder)
        try await client.send(endpoint)
    }

    func pingUltimZone() async throws -> Bool {
        let response: PingResponse = try await client.send(APIEndpoint(path: "/api/connectors/ultimzone/ping"))
        return response.ok
    }

    // MARK: Prowlarr — torrent/NZB indexer aggregator, real download client (see `DownloadClientConfig`)

    func prowlarrConfig() async throws -> ProwlarrConnectorConfig {
        try await client.send(APIEndpoint(path: "/api/connectors/prowlarr"))
    }

    func updateProwlarr(_ config: ProwlarrConnectorConfig) async throws {
        let endpoint = try APIEndpoint.json("/api/connectors/prowlarr", method: .put, body: config, encoder: await client.jsonEncoder)
        try await client.send(endpoint)
    }

    /// Unlike the other connectors' `ping`, also returns the Prowlarr server's own version.
    func pingProwlarr() async throws -> String? {
        let response: PingVersionResponse = try await client.send(APIEndpoint(path: "/api/connectors/prowlarr/ping"))
        return response.version
    }

    func prowlarrIndexers() async throws -> [ProwlarrIndexer] {
        let response: IndexersResponse = try await client.send(APIEndpoint(path: "/api/connectors/prowlarr/indexers"))
        return response.indexers
    }

    func prowlarrDownloadClients() async throws -> [ProwlarrDownloadClient] {
        let response: DownloadClientsResponse = try await client.send(APIEndpoint(path: "/api/connectors/prowlarr/download-clients"))
        return response.downloadClients
    }

    @discardableResult
    func updateProwlarrIndexerCategories(id: Int, categoryIds: [Int], searchEnabled: Bool) async throws -> [Int] {
        struct Payload: Encodable { let categoryIds: [Int]; let searchEnabled: Bool }
        let endpoint = try APIEndpoint.json(
            "/api/connectors/prowlarr/indexers/\(id)/categories", method: .put,
            body: Payload(categoryIds: categoryIds, searchEnabled: searchEnabled), encoder: await client.jsonEncoder
        )
        let response: IndexerCategoriesResponse = try await client.send(endpoint)
        return response.selectedCategories
    }

    // MARK: Download client — the actual torrent client Prowlarr grabs land on

    func downloadClientConfig() async throws -> DownloadClientConfig {
        try await client.send(APIEndpoint(path: "/api/connectors/downloadclient"))
    }

    @discardableResult
    func updateDownloadClient(_ config: DownloadClientConfig) async throws -> DownloadClientConfig {
        let endpoint = try APIEndpoint.json("/api/connectors/downloadclient", method: .put, body: config, encoder: await client.jsonEncoder)
        return try await client.send(endpoint)
    }

    func testDownloadClient() async throws -> String {
        let response: TestResponse = try await client.send(
            APIEndpoint(path: "/api/connectors/downloadclient/test", method: .post, contentType: nil)
        )
        return response.message ?? "Connexion réussie."
    }

    // MARK: Email notification prefs (admin-wide, not SMTP config)

    func emailPrefs() async throws -> EmailNotificationPrefs {
        try await client.send(APIEndpoint(path: "/api/connectors/email"))
    }

    func updateEmailPrefs(_ prefs: EmailNotificationPrefs) async throws {
        let endpoint = try APIEndpoint.json("/api/connectors/email", method: .put, body: prefs, encoder: await client.jsonEncoder)
        try await client.send(endpoint)
    }

    // MARK: Google Books

    func googleBooksConfig() async throws -> APIKeyConnectorConfig {
        try await client.send(APIEndpoint(path: "/api/connectors/googlebooks"))
    }

    @discardableResult
    func updateGoogleBooks(_ config: APIKeyConnectorConfig) async throws -> APIKeyConnectorConfig {
        let endpoint = try APIEndpoint.json("/api/connectors/googlebooks", method: .put, body: config, encoder: await client.jsonEncoder)
        return try await client.send(endpoint)
    }

    func testGoogleBooks(apiKey: String) async throws -> String {
        struct Payload: Encodable { let apiKey: String }
        let endpoint = try APIEndpoint.json(
            "/api/connectors/googlebooks/test", method: .post, body: Payload(apiKey: apiKey), encoder: await client.jsonEncoder
        )
        let response: TestResponse = try await client.send(endpoint)
        return response.message ?? "Clé valide."
    }

    // MARK: Hardcover

    func hardcoverConfig() async throws -> APIKeyConnectorConfig {
        try await client.send(APIEndpoint(path: "/api/connectors/hardcover"))
    }

    @discardableResult
    func updateHardcover(_ config: APIKeyConnectorConfig) async throws -> APIKeyConnectorConfig {
        let endpoint = try APIEndpoint.json("/api/connectors/hardcover", method: .put, body: config, encoder: await client.jsonEncoder)
        return try await client.send(endpoint)
    }

    func testHardcover(apiKey: String) async throws -> String {
        struct Payload: Encodable { let apiKey: String }
        let endpoint = try APIEndpoint.json(
            "/api/connectors/hardcover/test", method: .post, body: Payload(apiKey: apiKey), encoder: await client.jsonEncoder
        )
        let response: TestResponse = try await client.send(endpoint)
        return response.message ?? "Clé valide."
    }

    // MARK: AI provider (recommendations)

    func aiProviderConfig() async throws -> AIProviderConfig {
        try await client.send(APIEndpoint(path: "/api/connectors/aiprovider"))
    }

    @discardableResult
    func updateAIProvider(_ config: AIProviderConfig) async throws -> AIProviderConfig {
        let endpoint = try APIEndpoint.json("/api/connectors/aiprovider", method: .put, body: config, encoder: await client.jsonEncoder)
        return try await client.send(endpoint)
    }

    /// Live model list straight from OpenAI/Claude (400 for Ollama). `apiKey` empty or masked
    /// makes the server use the already-saved key.
    func aiProviderModels(provider: AIProviderConfig.Provider, apiKey: String) async throws -> [String] {
        struct Payload: Encodable { let provider: String; let apiKey: String }
        struct Response: Decodable { let models: [String] }
        let endpoint = try APIEndpoint.json(
            "/api/connectors/aiprovider/models", method: .post,
            body: Payload(provider: provider.rawValue, apiKey: apiKey), encoder: await client.jsonEncoder
        )
        let response: Response = try await client.send(endpoint)
        return response.models
    }

    func apnsConfig() async throws -> APNsConfig {
        try await client.send(APIEndpoint(path: "/api/connectors/apns"))
    }

    func updateAPNs(_ config: APNsConfig) async throws -> APNsConfig {
        let endpoint = try APIEndpoint.json("/api/connectors/apns", method: .put, body: config, encoder: await client.jsonEncoder)
        return try await client.send(endpoint)
    }

    func testAIProvider(_ config: AIProviderConfig) async throws -> String {
        let endpoint = try APIEndpoint.json("/api/connectors/aiprovider/test", method: .post, body: config, encoder: await client.jsonEncoder)
        let response: TestResponse = try await client.send(endpoint)
        return response.message ?? "Connexion réussie."
    }

    // MARK: Outbound proxy

    func proxyConfig() async throws -> ProxyConfig {
        try await client.send(APIEndpoint(path: "/api/connectors/proxy"))
    }

    @discardableResult
    func updateProxy(_ config: ProxyConfig) async throws -> ProxyConfig {
        let endpoint = try APIEndpoint.json("/api/connectors/proxy", method: .put, body: config, encoder: await client.jsonEncoder)
        return try await client.send(endpoint)
    }

    func testProxy(_ config: ProxyConfig) async throws -> String {
        let endpoint = try APIEndpoint.json("/api/connectors/proxy/test", method: .post, body: config, encoder: await client.jsonEncoder)
        let response: TestResponse = try await client.send(endpoint)
        return response.message ?? "Proxy fonctionnel."
    }

    // MARK: Email provider (SMTP/Resend)

    func emailProviderConfig() async throws -> EmailProviderConfig {
        try await client.send(APIEndpoint(path: "/api/connectors/emailprovider"))
    }

    @discardableResult
    func updateEmailProvider(_ config: EmailProviderConfig) async throws -> EmailProviderConfig {
        let endpoint = try APIEndpoint.json("/api/connectors/emailprovider", method: .put, body: config, encoder: await client.jsonEncoder)
        return try await client.send(endpoint)
    }

    func testEmailProvider(_ config: EmailProviderConfig, sendTo: String) async throws -> String {
        struct Payload: Encodable {
            let to: String
            let provider: String
            let smtpHost: String
            let smtpPort: Int
            let smtpSecure: Bool
            let username: String
            let fromAddress: String
            let fromName: String
            let apiKey: String
        }
        let payload = Payload(
            to: sendTo, provider: config.provider.rawValue, smtpHost: config.smtpHost, smtpPort: config.smtpPort,
            smtpSecure: config.smtpSecure, username: config.username, fromAddress: config.fromAddress,
            fromName: config.fromName, apiKey: config.apiKey
        )
        let endpoint = try APIEndpoint.json("/api/connectors/emailprovider/test", method: .post, body: payload, encoder: await client.jsonEncoder)
        let response: TestResponse = try await client.send(endpoint)
        return response.message ?? "Email de test envoyé."
    }

    // MARK: RSS

    func rssConfig() async throws -> RSSConfig {
        try await client.send(APIEndpoint(path: "/api/connectors/rss"))
    }

    @discardableResult
    func updateRSS(_ config: RSSConfig) async throws -> RSSConfig {
        let endpoint = try APIEndpoint.json("/api/connectors/rss", method: .put, body: config, encoder: await client.jsonEncoder)
        return try await client.send(endpoint)
    }
}
