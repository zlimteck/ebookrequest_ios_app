import Foundation

/// Server ground truth (`src/routes/connectors.js`) — verify against that file directly
/// rather than API.md, which has drifted from the real route set more than once.
struct ValentineConnectorConfig: Codable, Equatable, Sendable {
    var enabled: Bool
    var url: String
    var username: String
    /// Server sends `"••••••••"` when a password is already set, `""` otherwise. Sending the
    /// masked placeholder back unchanged is safe — the server ignores it (`password !== '••••••••'`).
    var password: String
    var hasPassword: Bool
    var cronInterval: Int
    var valentineFallbackToAdmin: Bool

    enum CodingKeys: String, CodingKey {
        case enabled, url, username, password, cronInterval, valentineFallbackToAdmin
        case hasPassword = "_hasPassword"
    }
}

struct AnnasArchiveConfig: Codable, Equatable, Sendable {
    var enabled: Bool
    var url: String
    var lang: String?
    /// Optional paid-member API key ("Brilliant Bookworm" tier and above, found on Anna's
    /// Archive's own "Mon compte" page) — used only for `fast_download.json` direct downloads,
    /// NOT search (still behind their anti-bot challenge regardless of membership tier). Server
    /// masks it the same way as every other secret in this schema (`"••••••••"`/`_hasApiKey`);
    /// falls back to the existing scraping path if absent, invalid, or the call fails.
    var apiKey: String = ""
    var hasApiKey: Bool = false

    enum CodingKeys: String, CodingKey {
        case enabled, url, lang, apiKey
        case hasApiKey = "_hasApiKey"
    }
}

/// `GET/PUT /api/connectors/libgen` and `/fourtoutici` — same shape for both, just enabled + a
/// configurable mirror URL (both domains change occasionally due to ISP DNS blocks).
struct SimpleConnectorConfig: Codable, Equatable, Sendable {
    var enabled: Bool
    var url: String
}

/// `GET/PUT /api/connectors/ultimzone` — a search-only forum connector (BD/Comics/Mangas/
/// Romans/Livres), no automated download: the forum only lists links to third-party hosts
/// (1fichier, Uptobox...), so an admin opens the topic link and fetches the file by hand.
/// Auth is two separate session values pasted from the admin's own logged-in browser (no
/// programmatic login — the site's login page has an hCaptcha), each encrypted/masked
/// independently server-side, same `"••••••••"`/`_hasX` pattern as `ValentineConnectorConfig`'s
/// password.
struct UltimZoneConnectorConfig: Codable, Equatable, Sendable {
    var enabled: Bool
    var url: String
    var phpsessid: String
    var hasPhpsessid: Bool
    var fluxCookie: String
    var hasFluxCookie: Bool

    enum CodingKeys: String, CodingKey {
        case enabled, url, phpsessid, fluxCookie
        case hasPhpsessid = "_hasPhpsessid"
        case hasFluxCookie = "_hasFluxCookie"
    }
}

/// `GET/PUT /api/connectors/prowlarr` — aggregator of torrent/NZB indexers, real REST API
/// (`X-Api-Key` header), no scraping. Enabling it exposes a "Prowlarr" direct-search source
/// to every signed-in user (`/api/requests/prowlarr-search`), with real automatic download
/// (unlike Fourtoutici/Valentine, asynchronous — see `ProwlarrSearchResult`/`DirectDownloadResult`).
struct ProwlarrConnectorConfig: Codable, Equatable, Sendable {
    var enabled: Bool
    var url: String
    var apiKey: String
    var hasApiKey: Bool

    enum CodingKeys: String, CodingKey {
        case enabled, url, apiKey
        case hasApiKey = "_hasApiKey"
    }
}

/// `GET /api/connectors/prowlarr/download-clients` — clients already configured directly in
/// Prowlarr itself, used only to *suggest* prefill values for `DownloadClientConfig` (never
/// written anywhere automatically) — Prowlarr's own API never returns the client's password, so
/// `suggestedUrl`/`suggestedUsername`/`suggestedType` are the most this can prefill.
struct ProwlarrDownloadClient: Decodable, Identifiable, Equatable, Sendable {
    let id: Int
    let name: String
    let implementation: String
    let protocolName: String
    let enabled: Bool
    /// Matches `DownloadClientConfig.ClientType.rawValue` when Prowlarr's own client type is one
    /// of the four this app supports — `nil` for anything else (e.g. SABnzbd, NZBGet).
    let suggestedType: String?
    let suggestedUrl: String?
    let suggestedUsername: String?

    enum CodingKeys: String, CodingKey {
        case id, name, implementation, protocolName = "protocol", enabled, suggestedType, suggestedUrl, suggestedUsername
    }
}

/// `GET /api/connectors/prowlarr/indexers` — one entry per indexer configured directly in
/// Prowlarr; `availableCategories` comes straight from that indexer's own Torznab/Newznab
/// capabilities, `selectedCategories`/`searchEnabled` are EbookRequest-only preferences never
/// written back to Prowlarr itself (see `PUT .../indexers/:id/categories`).
struct ProwlarrIndexer: Decodable, Identifiable, Equatable, Sendable {
    struct Category: Decodable, Identifiable, Equatable, Sendable {
        let id: Int
        let name: String
    }

    let id: Int
    let name: String
    let protocolName: String
    let enabled: Bool
    let priority: Int?
    let availableCategories: [Category]
    let selectedCategories: [Int]
    let searchEnabled: Bool

    enum CodingKeys: String, CodingKey {
        case id, name, protocolName = "protocol", enabled, priority, availableCategories, selectedCategories, searchEnabled
    }
}

/// `GET/PUT /api/connectors/downloadclient` — direct connection to the torrent client
/// (qBittorrent/rTorrent/Deluge/Transmission) that actually runs the downloads Prowlarr grabs;
/// distinct from Prowlarr's own knowledge of it (its API never returns the client's password).
/// Needed to poll download state and fetch the finished file once a torrent completes.
struct DownloadClientConfig: Codable, Equatable, Sendable {
    enum ClientType: String, Codable, CaseIterable, Identifiable, Sendable {
        case qbittorrent, transmission, deluge, rtorrent
        var id: String { rawValue }
        var displayName: String {
            switch self {
            case .qbittorrent: return "qBittorrent"
            case .transmission: return "Transmission"
            case .deluge: return "Deluge"
            case .rtorrent: return "rTorrent / ruTorrent"
            }
        }
    }
    enum FileAccessMode: String, Codable, CaseIterable, Identifiable, Sendable {
        case local, webdav
        var id: String { rawValue }
        var displayName: String {
            switch self {
            case .local: return "Volume local partagé"
            case .webdav: return "WebDAV distant"
            }
        }
    }

    var downloadClientType: String
    var url: String
    var downloadClientUsername: String
    /// Server sends `"••••••••"` when a password is already set, same masking convention as
    /// every other secret in this schema.
    var password: String
    var hasPassword: Bool
    var fileAccessMode: String
    var fileAccessLocalPath: String
    var fileAccessWebdavUrl: String
    var fileAccessWebdavUsername: String
    var fileAccessWebdavBasePath: String
    /// Reused as the WebDAV password field (`fileAccessMode == "webdav"`) — same field name the
    /// server expects, not an actual API key here.
    var apiKey: String
    var hasApiKey: Bool

    enum CodingKeys: String, CodingKey {
        case downloadClientType, url, downloadClientUsername, password
        case hasPassword = "_hasPassword"
        case fileAccessMode, fileAccessLocalPath, fileAccessWebdavUrl, fileAccessWebdavUsername, fileAccessWebdavBasePath, apiKey
        case hasApiKey = "_hasApiKey"
    }
}

struct EmailNotificationPrefs: Codable, Equatable, Sendable {
    var enabled: Bool
    var notifyOnNewRequest: Bool
    var notifyOnComplete: Bool
    var notifyOnCancel: Bool
    var notifyOnComment: Bool
    var notifyOnReport: Bool
    var notifyOnNewUser: Bool
    var notifyOnDownloadFailed: Bool
}

/// Shared shape for the API-key-only connectors (Google Books, Hardcover): a toggle plus
/// a key that the server always echoes back masked (`"••••••••"`) once set. Sending the
/// masked placeholder back unchanged is safe — the server ignores it (`apiKey !== '••••••••'`).
struct APIKeyConnectorConfig: Codable, Equatable, Sendable {
    var enabled: Bool
    var apiKey: String
    var hasApiKey: Bool

    enum CodingKeys: String, CodingKey {
        case enabled, apiKey
        case hasApiKey = "_hasApiKey"
    }
}

struct AIProviderConfig: Codable, Equatable, Sendable {
    enum Provider: String, Codable, CaseIterable, Identifiable, Sendable {
        case openai, claude, ollama
        var id: String { rawValue }
        var displayName: String {
            switch self {
            case .openai: return "OpenAI"
            case .claude: return "Claude"
            case .ollama: return "Ollama"
            }
        }
    }

    var enabled: Bool
    var provider: Provider
    var model: String
    var url: String
    var apiKey: String
    var hasApiKey: Bool
    /// Monthly automatic bestseller generation / weekly automatic recommendations refresh
    /// (newer server versions, both on by default) — absent on older instances, hence the lenient decode.
    var bestsellerAutoGenerate: Bool
    var recommendationsAutoRefresh: Bool

    enum CodingKeys: String, CodingKey {
        case enabled, provider, model, url, apiKey
        case hasApiKey = "_hasApiKey"
        case bestsellerAutoGenerate, recommendationsAutoRefresh
    }

    init(enabled: Bool, provider: Provider, model: String, url: String, apiKey: String, hasApiKey: Bool,
         bestsellerAutoGenerate: Bool = true, recommendationsAutoRefresh: Bool = true) {
        self.enabled = enabled
        self.provider = provider
        self.model = model
        self.url = url
        self.apiKey = apiKey
        self.hasApiKey = hasApiKey
        self.bestsellerAutoGenerate = bestsellerAutoGenerate
        self.recommendationsAutoRefresh = recommendationsAutoRefresh
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        enabled = try container.decode(Bool.self, forKey: .enabled)
        provider = try container.decode(Provider.self, forKey: .provider)
        model = try container.decode(String.self, forKey: .model)
        url = try container.decode(String.self, forKey: .url)
        apiKey = try container.decode(String.self, forKey: .apiKey)
        hasApiKey = try container.decode(Bool.self, forKey: .hasApiKey)
        bestsellerAutoGenerate = try container.decodeIfPresent(Bool.self, forKey: .bestsellerAutoGenerate) ?? true
        recommendationsAutoRefresh = try container.decodeIfPresent(Bool.self, forKey: .recommendationsAutoRefresh) ?? true
    }
}

struct ProxyConfig: Codable, Equatable, Sendable {
    var enabled: Bool
    var url: String
    /// `"default"` or `"fallback"` — see `ConnectorsView` for what each means.
    var mode: String
    var username: String
    var password: String
    var hasPassword: Bool

    enum CodingKeys: String, CodingKey {
        case enabled, url, mode, username, password
        case hasPassword = "_hasPassword"
    }
}

struct EmailProviderConfig: Codable, Equatable, Sendable {
    enum Provider: String, Codable, CaseIterable, Identifiable, Sendable {
        case smtp, resend
        var id: String { rawValue }
        var displayName: String {
            switch self {
            case .smtp: return "SMTP"
            case .resend: return "Resend"
            }
        }
    }

    var enabled: Bool
    var provider: Provider
    var smtpHost: String
    var smtpPort: Int
    var smtpSecure: Bool
    var username: String
    var fromAddress: String
    var fromName: String
    var apiKey: String
    var hasApiKey: Bool
    /// Resend webhook (SVIX) signing secret — only meaningful when `provider == .resend`. Used
    /// by the server to verify inbound delivery-status webhooks from Resend; was a fixed
    /// `.env` value before, now configurable per-instance like every other secret here.
    var resendWebhookSecret: String = ""
    var hasResendWebhookSecret: Bool = false

    enum CodingKeys: String, CodingKey {
        case enabled, provider, smtpHost, smtpPort, smtpSecure, username, fromAddress, fromName, apiKey, resendWebhookSecret
        case hasApiKey = "_hasApiKey"
        case hasResendWebhookSecret = "_hasResendWebhookSecret"
    }
}

struct RSSConfig: Codable, Equatable, Sendable {
    var enabled: Bool
    var url: String
}

struct APNsConfig: Codable, Equatable, Sendable {
    enum Mode: String, Codable, CaseIterable, Identifiable, Sendable {
        case direct, relay
        var id: String { rawValue }
        var displayName: String {
            switch self {
            case .direct: return "Direct (clé .p8)"
            case .relay: return "Relais externe"
            }
        }
    }

    var enabled: Bool
    var mode: Mode
    /// The `.p8` key content, direct mode only — masked (`"••••••••"`) once set, like other
    /// key-based connectors.
    var apiKey: String
    var hasApiKey: Bool
    var keyId: String
    var teamId: String
    var bundleId: String
    var production: Bool
    /// Relay mode only.
    var relayUrl: String
    var relayToken: String
    var hasRelayToken: Bool

    enum CodingKeys: String, CodingKey {
        case enabled, mode, apiKey, keyId, teamId, bundleId, production, relayUrl, relayToken
        case hasApiKey = "_hasApiKey"
        case hasRelayToken = "_hasRelayToken"
    }
}
