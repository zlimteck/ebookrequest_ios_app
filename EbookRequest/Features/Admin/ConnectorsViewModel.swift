import Foundation
import Observation

@MainActor
@Observable
final class ConnectorsViewModel {
    /// Fetched alongside everything else in `load()`, used to show a small warning badge next
    /// to a section's header when that specific connector is the one behind the "X service(s)
    /// indisponible(s)" count shown on `AdminHomeView` — without this, an admin who taps through
    /// from that badge has no way to tell which section to actually look at.
    var health: ServicesHealth?

    func isUnhealthy(_ entryName: String) -> Bool {
        guard let entry = health?.entries.first(where: { $0.name == entryName }) else { return false }
        return entry.status?.isEnabled == true && entry.status?.isHealthy == false
    }

    // Valentine
    var valentineEnabled = false
    var valentineURL = ""
    var valentineUsername = ""
    var valentinePassword = ""
    var valentineHasPassword = false
    var valentineCronInterval = 6
    var valentineFallbackToAdmin = false
    var valentineNextScan: Date?
    var valentineTestResult: String?
    var isSavingValentine = false
    var isTestingValentine = false
    var valentineErrorMessage: String?

    // Anna's Archive
    var annasEnabled = false
    var annasURL = ""
    var annasLang = ""
    /// Optional paid-member API key, download-only (search stays behind Anna's Archive's own
    /// anti-bot challenge regardless of membership tier) — see `AnnasArchiveConfig`.
    var annasApiKey = ""
    var annasHasApiKey = false
    var annasPingResult: Bool?
    var isSavingAnnas = false
    var isPingingAnnas = false
    var annasErrorMessage: String?

    // LibGen (fallback when Anna's Archive is behind its anti-bot challenge)
    var libgenEnabled = false
    var libgenURL = ""
    var libgenPingResult: Bool?
    var isSavingLibgen = false
    var isPingingLibgen = false
    var libgenErrorMessage: String?

    // Suivi d'auteurs (issue #48) — instance-wide toggle + per-user follow limit, admin-only
    var authorFollowEnabled = false
    /// `-1` means unlimited (mirrors the server's own `Math.max(-1, ...)` clamp) — kept as its
    /// own text field (not a stepper) since an admin typing "50" is faster than tapping +1 fifty
    /// times, same reasoning as the existing numeric fields elsewhere in this screen.
    var authorFollowMaxPerUserText = "50"
    var isSavingAuthorFollow = false
    var authorFollowErrorMessage: String?

    // Prochaines sorties (issue #52) — instance-wide toggle + Hardcover language filter
    var upcomingReleasesEnabled = false
    var upcomingReleasesHardcoverLanguage = "all"
    var isSavingUpcomingReleases = false
    var upcomingReleasesErrorMessage: String?

    // Fourtoutici
    var fourtouticiEnabled = false
    var fourtouticiURL = ""
    var fourtouticiPingResult: Bool?
    var isSavingFourtoutici = false
    var isPingingFourtoutici = false
    var fourtouticiErrorMessage: String?

    // Ultim-Zone (forum BD/Comics/Mangas, recherche seule — pas de téléchargement auto, deux
    // secrets de session collés depuis le navigateur de l'admin, chacun masqué séparément)
    var ultimZoneEnabled = false
    var ultimZoneURL = ""
    var ultimZonePhpsessid = ""
    var ultimZoneHasPhpsessid = false
    var ultimZoneFluxCookie = ""
    var ultimZoneHasFluxCookie = false
    var ultimZonePingResult: Bool?
    var isSavingUltimZone = false
    var isPingingUltimZone = false
    var ultimZoneErrorMessage: String?

    // Prowlarr (torrent/NZB indexer aggregator, real automatic download)
    var prowlarrEnabled = false
    var prowlarrURL = ""
    var prowlarrApiKey = ""
    var prowlarrHasApiKey = false
    var prowlarrPingResult: Bool?
    var prowlarrPingVersion: String?
    var isSavingProwlarr = false
    var isPingingProwlarr = false
    var prowlarrErrorMessage: String?
    var prowlarrIndexers: [ProwlarrIndexer] = []
    var isLoadingProwlarrIndexers = false
    var prowlarrIndexersErrorMessage: String?

    // Download client — the actual torrent client Prowlarr's grabs land on
    var downloadClientType = DownloadClientConfig.ClientType.qbittorrent
    var downloadClientURL = ""
    var downloadClientUsername = ""
    var downloadClientPassword = ""
    var downloadClientHasPassword = false
    var fileAccessMode = DownloadClientConfig.FileAccessMode.local
    var fileAccessLocalPath = ""
    var fileAccessWebdavUrl = ""
    var fileAccessWebdavUsername = ""
    var fileAccessWebdavBasePath = ""
    var fileAccessWebdavPassword = ""
    var fileAccessWebdavHasPassword = false
    var isSavingDownloadClient = false
    var isTestingDownloadClient = false
    var downloadClientTestResult: String?
    var downloadClientErrorMessage: String?
    var prowlarrDownloadClients: [ProwlarrDownloadClient] = []
    var isLoadingProwlarrDownloadClients = false
    var prowlarrDownloadClientsErrorMessage: String?

    // Email notification prefs
    var emailEnabled = true
    var emailNotifyNewRequest = true
    var emailNotifyComplete = true
    var emailNotifyCancel = true
    var emailNotifyComment = true
    var emailNotifyReport = true
    var emailNotifyNewUser = true
    var emailNotifyDownloadFailed = true
    var isSavingEmail = false
    var emailErrorMessage: String?

    // Google Books
    var googleBooksEnabled = false
    var googleBooksApiKey = ""
    var googleBooksHasApiKey = false
    var googleBooksTestResult: String?
    var isSavingGoogleBooks = false
    var isTestingGoogleBooks = false
    var googleBooksErrorMessage: String?

    // Hardcover
    var hardcoverEnabled = false
    var hardcoverApiKey = ""
    var hardcoverHasApiKey = false
    var hardcoverTestResult: String?
    var isSavingHardcover = false
    var isTestingHardcover = false
    var hardcoverErrorMessage: String?

    // AI provider
    var aiEnabled = false
    var aiProvider: AIProviderConfig.Provider = .openai
    var aiModel = ""
    var aiURL = ""
    var aiApiKey = ""
    var aiHasApiKey = false
    var aiBestsellerAutoGenerate = true
    var aiRecommendationsAutoRefresh = true
    var aiAvailableModels: [String] = []
    var isLoadingAIModels = false
    var aiModelsError: String?
    var aiTestResult: String?
    var isSavingAI = false
    var isTestingAI = false
    var aiErrorMessage: String?

    // APNs (native iOS push)
    var apnsEnabled = false
    var apnsMode: APNsConfig.Mode = .direct
    var apnsApiKey = ""
    var apnsHasApiKey = false
    var apnsKeyId = ""
    var apnsTeamId = ""
    var apnsBundleId = "com.ebookrequest.ios.full"
    var apnsProduction = true
    var apnsRelayUrl = ""
    var apnsRelayToken = ""
    var apnsHasRelayToken = false
    var isSavingAPNs = false
    var apnsErrorMessage: String?
    var isRequestingRelayAccess = false
    var relayRequestMessage: String?
    var relayStatus: APNsRelayStatus? {
        didSet { UserDefaults.standard.set(relayStatus?.rawValue, forKey: Self.relayStatusDefaultsKey) }
    }
    var isCheckingRelayStatus = false
    var relayErrorMessage: String?

    private static let relayStatusDefaultsKey = "apnsRelayStatus"
    private let relayTokenStore = APNsRelayTokenStore()

    // Outbound proxy
    var proxyEnabled = false
    var proxyURL = ""
    var proxyMode = "fallback"
    var proxyUsername = ""
    var proxyPassword = ""
    var proxyHasPassword = false
    var proxyTestResult: String?
    var isSavingProxy = false
    var isTestingProxy = false
    var proxyErrorMessage: String?

    // Email provider (SMTP/Resend)
    var emailProviderEnabled = false
    var emailProvider: EmailProviderConfig.Provider = .smtp
    var smtpHost = ""
    var smtpPort = 465
    var smtpSecure = true
    var emailProviderUsername = ""
    var fromAddress = ""
    var fromName = ""
    var emailProviderApiKey = ""
    var emailProviderHasApiKey = false
    var resendWebhookSecret = ""
    var resendWebhookHasSecret = false
    var testEmailRecipient = ""
    var emailProviderTestResult: String?
    var isSavingEmailProvider = false
    var isTestingEmailProvider = false
    var emailProviderErrorMessage: String?

    // RSS
    var rssEnabled = false
    var rssURL = ""
    var isSavingRSS = false
    var rssErrorMessage: String?

    // Search cache
    var isClearingSearchCache = false
    var searchCacheClearedCount: Int?
    var searchCacheErrorMessage: String?

    var isLoading = false
    var errorMessage: String?

    private let service: ConnectorsService
    private let adminService: AdminService

    init(client: APIClient) {
        self.service = ConnectorsService(client: client)
        self.adminService = AdminService(client: client)
        if let raw = UserDefaults.standard.string(forKey: Self.relayStatusDefaultsKey) {
            self.relayStatus = APNsRelayStatus(rawValue: raw)
        }
    }

    func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        // Fired off in parallel with everything else below, not awaited up front — the health
        // check alone can take several seconds (each service it probes has its own network
        // round-trip/timeout server-side), and blocking the whole screen on it before even
        // starting to load the connector configs made every field visibly slower to appear.
        async let healthResult = adminService.health()
        do {
            async let valentine = service.valentineConfig()
            async let annas = service.annasArchiveConfig()
            async let libgen = service.libgenConfig()
            async let fourtoutici = service.fourtouticiConfig()
            async let ultimZone = service.ultimZoneConfig()
            async let prowlarr = service.prowlarrConfig()
            async let downloadClient = service.downloadClientConfig()
            async let email = service.emailPrefs()
            async let nextScan = service.valentineNextScan()
            async let authorFollow = adminService.authorFollowConfig()
            async let upcomingReleases = adminService.upcomingReleasesAdminConfig()

            let v = try await valentine
            valentineEnabled = v.enabled
            valentineURL = v.url
            valentineUsername = v.username
            valentinePassword = v.password
            valentineHasPassword = v.hasPassword
            valentineCronInterval = v.cronInterval
            valentineFallbackToAdmin = v.valentineFallbackToAdmin

            let a = try await annas
            annasEnabled = a.enabled
            annasURL = a.url
            annasLang = a.lang ?? ""
            annasApiKey = a.apiKey
            annasHasApiKey = a.hasApiKey

            let lg = try? await libgen
            libgenEnabled = lg?.enabled ?? false
            libgenURL = lg?.url ?? ""

            let ftc = try? await fourtoutici
            fourtouticiEnabled = ftc?.enabled ?? false
            fourtouticiURL = ftc?.url ?? ""

            let uz = try? await ultimZone
            ultimZoneEnabled = uz?.enabled ?? false
            ultimZoneURL = uz?.url ?? ""
            ultimZonePhpsessid = uz?.phpsessid ?? ""
            ultimZoneHasPhpsessid = uz?.hasPhpsessid ?? false
            ultimZoneFluxCookie = uz?.fluxCookie ?? ""
            ultimZoneHasFluxCookie = uz?.hasFluxCookie ?? false

            let pw = try? await prowlarr
            prowlarrEnabled = pw?.enabled ?? false
            prowlarrURL = pw?.url ?? ""
            prowlarrApiKey = pw?.apiKey ?? ""
            prowlarrHasApiKey = pw?.hasApiKey ?? false

            let dc = try? await downloadClient
            downloadClientType = DownloadClientConfig.ClientType(rawValue: dc?.downloadClientType ?? "") ?? .qbittorrent
            downloadClientURL = dc?.url ?? ""
            downloadClientUsername = dc?.downloadClientUsername ?? ""
            downloadClientPassword = dc?.password ?? ""
            downloadClientHasPassword = dc?.hasPassword ?? false
            fileAccessMode = DownloadClientConfig.FileAccessMode(rawValue: dc?.fileAccessMode ?? "") ?? .local
            fileAccessLocalPath = dc?.fileAccessLocalPath ?? ""
            fileAccessWebdavUrl = dc?.fileAccessWebdavUrl ?? ""
            fileAccessWebdavUsername = dc?.fileAccessWebdavUsername ?? ""
            fileAccessWebdavBasePath = dc?.fileAccessWebdavBasePath ?? ""
            fileAccessWebdavPassword = dc?.apiKey ?? ""
            fileAccessWebdavHasPassword = dc?.hasApiKey ?? false

            let e = try await email
            emailEnabled = e.enabled
            emailNotifyNewRequest = e.notifyOnNewRequest
            emailNotifyComplete = e.notifyOnComplete
            emailNotifyCancel = e.notifyOnCancel
            emailNotifyComment = e.notifyOnComment
            emailNotifyReport = e.notifyOnReport
            emailNotifyNewUser = e.notifyOnNewUser
            emailNotifyDownloadFailed = e.notifyOnDownloadFailed

            valentineNextScan = try? await nextScan

            async let googleBooks = service.googleBooksConfig()
            async let hardcover = service.hardcoverConfig()
            async let ai = service.aiProviderConfig()
            async let proxy = service.proxyConfig()
            async let emailProviderConfig = service.emailProviderConfig()
            async let rss = service.rssConfig()
            async let apns = service.apnsConfig()

            let gb = try await googleBooks
            googleBooksEnabled = gb.enabled
            googleBooksApiKey = gb.apiKey
            googleBooksHasApiKey = gb.hasApiKey

            let hc = try await hardcover
            hardcoverEnabled = hc.enabled
            hardcoverApiKey = hc.apiKey
            hardcoverHasApiKey = hc.hasApiKey

            let aiConfig = try await ai
            aiEnabled = aiConfig.enabled
            aiProvider = aiConfig.provider
            aiModel = aiConfig.model
            aiURL = aiConfig.url
            aiApiKey = aiConfig.apiKey
            aiHasApiKey = aiConfig.hasApiKey
            aiBestsellerAutoGenerate = aiConfig.bestsellerAutoGenerate
            aiRecommendationsAutoRefresh = aiConfig.recommendationsAutoRefresh

            let px = try await proxy
            proxyEnabled = px.enabled
            proxyURL = px.url
            proxyMode = px.mode
            proxyUsername = px.username
            proxyPassword = px.password
            proxyHasPassword = px.hasPassword

            let ep = try await emailProviderConfig
            emailProviderEnabled = ep.enabled
            emailProvider = ep.provider
            smtpHost = ep.smtpHost
            smtpPort = ep.smtpPort
            smtpSecure = ep.smtpSecure
            emailProviderUsername = ep.username
            fromAddress = ep.fromAddress
            fromName = ep.fromName
            emailProviderApiKey = ep.apiKey
            emailProviderHasApiKey = ep.hasApiKey
            resendWebhookSecret = ep.resendWebhookSecret
            resendWebhookHasSecret = ep.hasResendWebhookSecret

            let rssConfig = try await rss
            rssEnabled = rssConfig.enabled
            rssURL = rssConfig.url

            let apnsConfig = try await apns
            apnsEnabled = apnsConfig.enabled
            apnsMode = apnsConfig.mode
            apnsApiKey = apnsConfig.apiKey
            apnsHasApiKey = apnsConfig.hasApiKey
            apnsKeyId = apnsConfig.keyId
            apnsTeamId = apnsConfig.teamId
            apnsBundleId = apnsConfig.bundleId
            apnsProduction = apnsConfig.production
            apnsRelayUrl = apnsConfig.relayUrl
            apnsRelayToken = apnsConfig.relayToken
            apnsHasRelayToken = apnsConfig.hasRelayToken

            let af = try await authorFollow
            authorFollowEnabled = af.enabled
            authorFollowMaxPerUserText = "\(af.maxAuthorsPerUser)"

            let ur = try await upcomingReleases
            upcomingReleasesEnabled = ur.enabled
            upcomingReleasesHardcoverLanguage = ur.hardcoverLanguage
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
        // Awaited last and separately from the `do` block above: it was kicked off in parallel
        // at the very top of `load()`, so by now it's either already finished or about to be —
        // this never adds extra wait time on top of the connector configs themselves.
        health = try? await healthResult
    }

    // MARK: APNs

    func saveAPNs() async {
        isSavingAPNs = true
        apnsErrorMessage = nil
        defer { isSavingAPNs = false }
        let config = APNsConfig(
            enabled: apnsEnabled, mode: apnsMode, apiKey: apnsApiKey, hasApiKey: apnsHasApiKey,
            keyId: apnsKeyId, teamId: apnsTeamId, bundleId: apnsBundleId, production: apnsProduction,
            relayUrl: apnsRelayUrl, relayToken: apnsRelayToken, hasRelayToken: apnsHasRelayToken
        )
        // Captured before the server's response overwrites `apnsRelayToken` with its masked
        // placeholder ("••••••••", same as every other secret in this app) — this is the only
        // point where whatever the user just typed/received is still the real value, so it's
        // the moment to persist it for `checkRelayStatus()`. Skip the placeholder itself, or an
        // unchanged save (e.g. toggling something else) would silently re-corrupt the store.
        if !apnsRelayToken.isEmpty && apnsRelayToken != "••••••••" {
            let domain = await service.client.configuredServerURL?.host ?? "instance-inconnue"
            try? relayTokenStore.save(apnsRelayToken, instanceId: domain)
        }
        do {
            let updated = try await service.updateAPNs(config)
            apnsApiKey = updated.apiKey
            apnsHasApiKey = updated.hasApiKey
            apnsRelayToken = updated.relayToken
            apnsHasRelayToken = updated.hasRelayToken
        } catch let error as APIError {
            apnsErrorMessage = error.errorDescription
        } catch {
            apnsErrorMessage = error.localizedDescription
        }
    }

    /// Self-service registration against the relay itself (a different host than this instance's
    /// own server) — the token comes back usable only once the relay's operator approves the
    /// pending request, but filling + saving it here means there's nothing left to do afterward.
    func requestRelayAccess() async {
        let trimmedURL = apnsRelayUrl.trimmingCharacters(in: .whitespaces)
        guard !trimmedURL.isEmpty else {
            relayErrorMessage = "Renseignez d'abord l'URL du relais."
            return
        }
        isRequestingRelayAccess = true
        relayErrorMessage = nil
        relayRequestMessage = nil
        defer { isRequestingRelayAccess = false }
        do {
            let domain = await service.client.configuredServerURL?.host ?? "instance-inconnue"
            let token = try await APNsRelayService().registerRequest(
                relayURL: trimmedURL, instanceId: domain, label: domain, domain: domain
            )
            apnsRelayToken = token
            try? relayTokenStore.save(token, instanceId: domain)
            await saveAPNs()
            relayStatus = .pending
            relayRequestMessage = "Demande envoyée à l'opérateur du relais. Le token est enregistré, mais ne fonctionnera qu'une fois la demande approuvée."
        } catch let error as APNsRelayError {
            relayErrorMessage = error.errorDescription
        } catch {
            relayErrorMessage = error.localizedDescription
        }
    }

    /// Lets the requester check on its own whether the relay's operator has approved it yet,
    /// using the instance's own token — no `ADMIN_SECRET` needed (that's for the relay operator
    /// only, see `RelayAdminViewModel`). Uses the real token from local Keychain storage, never
    /// `apnsRelayToken`: that field gets overwritten with the masked placeholder the app's own
    /// server echoes back after any `saveAPNs()`, same as every other secret in this app.
    func checkRelayStatus() async {
        let trimmedURL = apnsRelayUrl.trimmingCharacters(in: .whitespaces)
        let domain = await service.client.configuredServerURL?.host ?? "instance-inconnue"
        guard !trimmedURL.isEmpty, let realToken = relayTokenStore.load(instanceId: domain) else {
            relayErrorMessage = "Token du relais introuvable sur cet appareil ; refaites une demande d'accès."
            return
        }
        isCheckingRelayStatus = true
        relayErrorMessage = nil
        defer { isCheckingRelayStatus = false }
        do {
            relayStatus = try await APNsRelayService().status(relayURL: trimmedURL, token: realToken)
        } catch let error as APNsRelayError {
            relayErrorMessage = error.errorDescription
        } catch {
            relayErrorMessage = error.localizedDescription
        }
    }

    /// Self-service — the flip side of `requestRelayAccess()`: removes this instance from the
    /// relay entirely (`pending` or `active`). Irreversible; a fresh `POST /register-request`
    /// (new token, pending again) would be needed to get access back. Clears the local token too,
    /// so `checkRelayStatus()` can't be called against a token the relay no longer recognizes.
    func revokeRelayAccess() async {
        let trimmedURL = apnsRelayUrl.trimmingCharacters(in: .whitespaces)
        let domain = await service.client.configuredServerURL?.host ?? "instance-inconnue"
        guard !trimmedURL.isEmpty, let realToken = relayTokenStore.load(instanceId: domain) else {
            relayErrorMessage = "Token du relais introuvable sur cet appareil."
            return
        }
        isCheckingRelayStatus = true
        relayErrorMessage = nil
        defer { isCheckingRelayStatus = false }
        do {
            try await APNsRelayService().revoke(relayURL: trimmedURL, token: realToken)
            relayTokenStore.delete(instanceId: domain)
            relayStatus = nil
            relayRequestMessage = "Accès au relais révoqué."
        } catch let error as APNsRelayError {
            relayErrorMessage = error.errorDescription
        } catch {
            relayErrorMessage = error.localizedDescription
        }
    }

    // MARK: Google Books

    func saveGoogleBooks() async {
        isSavingGoogleBooks = true
        googleBooksErrorMessage = nil
        defer { isSavingGoogleBooks = false }
        let config = APIKeyConnectorConfig(enabled: googleBooksEnabled, apiKey: googleBooksApiKey, hasApiKey: googleBooksHasApiKey)
        do {
            let updated = try await service.updateGoogleBooks(config)
            googleBooksApiKey = updated.apiKey
            googleBooksHasApiKey = updated.hasApiKey
        } catch let error as APIError {
            googleBooksErrorMessage = error.errorDescription
        } catch {
            googleBooksErrorMessage = error.localizedDescription
        }
    }

    func testGoogleBooks() async {
        isTestingGoogleBooks = true
        googleBooksTestResult = nil
        googleBooksErrorMessage = nil
        defer { isTestingGoogleBooks = false }
        do {
            googleBooksTestResult = try await service.testGoogleBooks(apiKey: googleBooksApiKey)
        } catch let error as APIError {
            googleBooksErrorMessage = error.errorDescription
        } catch {
            googleBooksErrorMessage = error.localizedDescription
        }
    }

    // MARK: Hardcover

    func saveHardcover() async {
        isSavingHardcover = true
        hardcoverErrorMessage = nil
        defer { isSavingHardcover = false }
        let config = APIKeyConnectorConfig(enabled: hardcoverEnabled, apiKey: hardcoverApiKey, hasApiKey: hardcoverHasApiKey)
        do {
            let updated = try await service.updateHardcover(config)
            hardcoverApiKey = updated.apiKey
            hardcoverHasApiKey = updated.hasApiKey
        } catch let error as APIError {
            hardcoverErrorMessage = error.errorDescription
        } catch {
            hardcoverErrorMessage = error.localizedDescription
        }
    }

    func testHardcover() async {
        isTestingHardcover = true
        hardcoverTestResult = nil
        hardcoverErrorMessage = nil
        defer { isTestingHardcover = false }
        do {
            hardcoverTestResult = try await service.testHardcover(apiKey: hardcoverApiKey)
        } catch let error as APIError {
            hardcoverErrorMessage = error.errorDescription
        } catch {
            hardcoverErrorMessage = error.localizedDescription
        }
    }

    // MARK: AI provider

    private var currentAIConfig: AIProviderConfig {
        AIProviderConfig(enabled: aiEnabled, provider: aiProvider, model: aiModel, url: aiURL, apiKey: aiApiKey, hasApiKey: aiHasApiKey,
                         bestsellerAutoGenerate: aiBestsellerAutoGenerate, recommendationsAutoRefresh: aiRecommendationsAutoRefresh)
    }

    func saveAIProvider() async {
        isSavingAI = true
        aiErrorMessage = nil
        defer { isSavingAI = false }
        do {
            let updated = try await service.updateAIProvider(currentAIConfig)
            aiModel = updated.model
            aiURL = updated.url
            aiApiKey = updated.apiKey
            aiHasApiKey = updated.hasApiKey
        } catch let error as APIError {
            aiErrorMessage = error.errorDescription
        } catch {
            aiErrorMessage = error.localizedDescription
        }
    }

    func loadAIModels() async {
        isLoadingAIModels = true
        aiModelsError = nil
        defer { isLoadingAIModels = false }
        do {
            aiAvailableModels = try await service.aiProviderModels(provider: aiProvider, apiKey: aiApiKey)
        } catch let error as APIError {
            aiModelsError = error.errorDescription
        } catch {
            aiModelsError = error.localizedDescription
        }
    }

    func testAIProvider() async {
        isTestingAI = true
        aiTestResult = nil
        aiErrorMessage = nil
        defer { isTestingAI = false }
        do {
            aiTestResult = try await service.testAIProvider(currentAIConfig)
        } catch let error as APIError {
            aiErrorMessage = error.errorDescription
        } catch {
            aiErrorMessage = error.localizedDescription
        }
    }

    // MARK: Outbound proxy

    private var currentProxyConfig: ProxyConfig {
        ProxyConfig(enabled: proxyEnabled, url: proxyURL, mode: proxyMode, username: proxyUsername, password: proxyPassword, hasPassword: proxyHasPassword)
    }

    func saveProxy() async {
        isSavingProxy = true
        proxyErrorMessage = nil
        defer { isSavingProxy = false }
        do {
            let updated = try await service.updateProxy(currentProxyConfig)
            proxyURL = updated.url
            proxyMode = updated.mode
            proxyUsername = updated.username
            proxyPassword = updated.password
            proxyHasPassword = updated.hasPassword
        } catch let error as APIError {
            proxyErrorMessage = error.errorDescription
        } catch {
            proxyErrorMessage = error.localizedDescription
        }
    }

    func testProxy() async {
        isTestingProxy = true
        proxyTestResult = nil
        proxyErrorMessage = nil
        defer { isTestingProxy = false }
        do {
            proxyTestResult = try await service.testProxy(currentProxyConfig)
        } catch let error as APIError {
            proxyErrorMessage = error.errorDescription
        } catch {
            proxyErrorMessage = error.localizedDescription
        }
    }

    // MARK: Email provider (SMTP/Resend)

    private var currentEmailProviderConfig: EmailProviderConfig {
        EmailProviderConfig(
            enabled: emailProviderEnabled, provider: emailProvider, smtpHost: smtpHost, smtpPort: smtpPort,
            smtpSecure: smtpSecure, username: emailProviderUsername, fromAddress: fromAddress, fromName: fromName,
            apiKey: emailProviderApiKey, hasApiKey: emailProviderHasApiKey,
            resendWebhookSecret: resendWebhookSecret, hasResendWebhookSecret: resendWebhookHasSecret
        )
    }

    func saveEmailProvider() async {
        isSavingEmailProvider = true
        emailProviderErrorMessage = nil
        defer { isSavingEmailProvider = false }
        do {
            let updated = try await service.updateEmailProvider(currentEmailProviderConfig)
            smtpHost = updated.smtpHost
            smtpPort = updated.smtpPort
            smtpSecure = updated.smtpSecure
            emailProviderUsername = updated.username
            fromAddress = updated.fromAddress
            fromName = updated.fromName
            emailProviderApiKey = updated.apiKey
            emailProviderHasApiKey = updated.hasApiKey
            resendWebhookSecret = updated.resendWebhookSecret
            resendWebhookHasSecret = updated.hasResendWebhookSecret
        } catch let error as APIError {
            emailProviderErrorMessage = error.errorDescription
        } catch {
            emailProviderErrorMessage = error.localizedDescription
        }
    }

    func testEmailProvider() async {
        guard !testEmailRecipient.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        isTestingEmailProvider = true
        emailProviderTestResult = nil
        emailProviderErrorMessage = nil
        defer { isTestingEmailProvider = false }
        do {
            emailProviderTestResult = try await service.testEmailProvider(currentEmailProviderConfig, sendTo: testEmailRecipient)
        } catch let error as APIError {
            emailProviderErrorMessage = error.errorDescription
        } catch {
            emailProviderErrorMessage = error.localizedDescription
        }
    }

    // MARK: RSS

    func saveRSS() async {
        isSavingRSS = true
        rssErrorMessage = nil
        defer { isSavingRSS = false }
        do {
            let updated = try await service.updateRSS(RSSConfig(enabled: rssEnabled, url: rssURL))
            rssURL = updated.url
        } catch let error as APIError {
            rssErrorMessage = error.errorDescription
        } catch {
            rssErrorMessage = error.localizedDescription
        }
    }

    // MARK: Search cache

    func clearSearchCache() async {
        isClearingSearchCache = true
        searchCacheClearedCount = nil
        searchCacheErrorMessage = nil
        defer { isClearingSearchCache = false }
        do {
            searchCacheClearedCount = try await adminService.clearSearchCache()
        } catch let error as APIError {
            searchCacheErrorMessage = error.errorDescription
        } catch {
            searchCacheErrorMessage = error.localizedDescription
        }
    }

    func saveValentine() async {
        isSavingValentine = true
        valentineErrorMessage = nil
        defer { isSavingValentine = false }
        let config = ValentineConnectorConfig(
            enabled: valentineEnabled, url: valentineURL, username: valentineUsername,
            password: valentinePassword, hasPassword: valentineHasPassword,
            cronInterval: valentineCronInterval, valentineFallbackToAdmin: valentineFallbackToAdmin
        )
        do {
            let updated = try await service.updateValentine(config)
            valentineHasPassword = updated.hasPassword
            valentinePassword = updated.password
        } catch let error as APIError {
            valentineErrorMessage = error.errorDescription
        } catch {
            valentineErrorMessage = error.localizedDescription
        }
    }

    func testValentine() async {
        isTestingValentine = true
        valentineTestResult = nil
        valentineErrorMessage = nil
        defer { isTestingValentine = false }
        do {
            valentineTestResult = try await service.testValentine(username: valentineUsername, password: valentinePassword)
        } catch let error as APIError {
            valentineErrorMessage = error.errorDescription
        } catch {
            valentineErrorMessage = error.localizedDescription
        }
    }

    func saveAnnasArchive() async {
        isSavingAnnas = true
        annasErrorMessage = nil
        defer { isSavingAnnas = false }
        let config = AnnasArchiveConfig(
            enabled: annasEnabled, url: annasURL, lang: annasLang.isEmpty ? nil : annasLang,
            apiKey: annasApiKey, hasApiKey: annasHasApiKey
        )
        do {
            try await service.updateAnnasArchive(config)
        } catch let error as APIError {
            annasErrorMessage = error.errorDescription
        } catch {
            annasErrorMessage = error.localizedDescription
        }
    }

    func pingAnnasArchive() async {
        isPingingAnnas = true
        annasPingResult = nil
        annasErrorMessage = nil
        defer { isPingingAnnas = false }
        do {
            annasPingResult = try await service.pingAnnasArchive()
        } catch let error as APIError {
            annasPingResult = false
            annasErrorMessage = error.errorDescription
        } catch {
            annasPingResult = false
            annasErrorMessage = error.localizedDescription
        }
    }

    func saveAuthorFollow() async {
        isSavingAuthorFollow = true
        authorFollowErrorMessage = nil
        defer { isSavingAuthorFollow = false }
        // `-1` (unlimited) matches the server's own clamp — any other non-numeric/negative entry
        // falls back to the field's own displayed value rather than silently guessing at 50.
        let maxPerUser = Int(authorFollowMaxPerUserText) ?? -1
        do {
            try await adminService.updateAuthorFollow(AuthorFollowAdminConfig(enabled: authorFollowEnabled, maxAuthorsPerUser: maxPerUser))
        } catch let error as APIError {
            authorFollowErrorMessage = error.errorDescription
        } catch {
            authorFollowErrorMessage = error.localizedDescription
        }
    }

    func saveUpcomingReleases() async {
        isSavingUpcomingReleases = true
        upcomingReleasesErrorMessage = nil
        defer { isSavingUpcomingReleases = false }
        do {
            try await adminService.updateUpcomingReleases(
                UpcomingReleasesAdminConfig(enabled: upcomingReleasesEnabled, hardcoverLanguage: upcomingReleasesHardcoverLanguage)
            )
        } catch let error as APIError {
            upcomingReleasesErrorMessage = error.errorDescription
        } catch {
            upcomingReleasesErrorMessage = error.localizedDescription
        }
    }

    func saveLibgen() async {
        isSavingLibgen = true
        libgenErrorMessage = nil
        defer { isSavingLibgen = false }
        do {
            try await service.updateLibgen(SimpleConnectorConfig(enabled: libgenEnabled, url: libgenURL))
        } catch let error as APIError {
            libgenErrorMessage = error.errorDescription
        } catch {
            libgenErrorMessage = error.localizedDescription
        }
    }

    func pingLibgen() async {
        isPingingLibgen = true
        libgenPingResult = nil
        libgenErrorMessage = nil
        defer { isPingingLibgen = false }
        do {
            libgenPingResult = try await service.pingLibgen()
        } catch let error as APIError {
            libgenPingResult = false
            libgenErrorMessage = error.errorDescription
        } catch {
            libgenPingResult = false
            libgenErrorMessage = error.localizedDescription
        }
    }

    func saveFourtoutici() async {
        isSavingFourtoutici = true
        fourtouticiErrorMessage = nil
        defer { isSavingFourtoutici = false }
        do {
            try await service.updateFourtoutici(SimpleConnectorConfig(enabled: fourtouticiEnabled, url: fourtouticiURL))
        } catch let error as APIError {
            fourtouticiErrorMessage = error.errorDescription
        } catch {
            fourtouticiErrorMessage = error.localizedDescription
        }
    }

    func pingFourtoutici() async {
        isPingingFourtoutici = true
        fourtouticiPingResult = nil
        fourtouticiErrorMessage = nil
        defer { isPingingFourtoutici = false }
        do {
            fourtouticiPingResult = try await service.pingFourtoutici()
        } catch let error as APIError {
            fourtouticiPingResult = false
            fourtouticiErrorMessage = error.errorDescription
        } catch {
            fourtouticiPingResult = false
            fourtouticiErrorMessage = error.localizedDescription
        }
    }

    func saveUltimZone() async {
        isSavingUltimZone = true
        ultimZoneErrorMessage = nil
        defer { isSavingUltimZone = false }
        do {
            let config = UltimZoneConnectorConfig(
                enabled: ultimZoneEnabled, url: ultimZoneURL,
                phpsessid: ultimZonePhpsessid, hasPhpsessid: ultimZoneHasPhpsessid,
                fluxCookie: ultimZoneFluxCookie, hasFluxCookie: ultimZoneHasFluxCookie
            )
            try await service.updateUltimZone(config)
        } catch let error as APIError {
            ultimZoneErrorMessage = error.errorDescription
        } catch {
            ultimZoneErrorMessage = error.localizedDescription
        }
    }

    /// Saves first (same as the web's own "Tester" button) — a ping tests whatever's already
    /// persisted server-side, so an edited-but-unsaved cookie would otherwise test the stale one.
    func pingUltimZone() async {
        isPingingUltimZone = true
        ultimZonePingResult = nil
        ultimZoneErrorMessage = nil
        defer { isPingingUltimZone = false }
        do {
            let config = UltimZoneConnectorConfig(
                enabled: ultimZoneEnabled, url: ultimZoneURL,
                phpsessid: ultimZonePhpsessid, hasPhpsessid: ultimZoneHasPhpsessid,
                fluxCookie: ultimZoneFluxCookie, hasFluxCookie: ultimZoneHasFluxCookie
            )
            try await service.updateUltimZone(config)
            ultimZonePingResult = try await service.pingUltimZone()
        } catch let error as APIError {
            ultimZonePingResult = false
            ultimZoneErrorMessage = error.errorDescription
        } catch {
            ultimZonePingResult = false
            ultimZoneErrorMessage = error.localizedDescription
        }
    }

    // MARK: Prowlarr

    func saveProwlarr() async {
        isSavingProwlarr = true
        prowlarrErrorMessage = nil
        defer { isSavingProwlarr = false }
        do {
            let config = ProwlarrConnectorConfig(enabled: prowlarrEnabled, url: prowlarrURL, apiKey: prowlarrApiKey, hasApiKey: prowlarrHasApiKey)
            try await service.updateProwlarr(config)
        } catch let error as APIError {
            prowlarrErrorMessage = error.errorDescription
        } catch {
            prowlarrErrorMessage = error.localizedDescription
        }
    }

    /// Saves first, same reasoning as `pingUltimZone` above.
    func pingProwlarr() async {
        isPingingProwlarr = true
        prowlarrPingResult = nil
        prowlarrPingVersion = nil
        prowlarrErrorMessage = nil
        defer { isPingingProwlarr = false }
        do {
            let config = ProwlarrConnectorConfig(enabled: prowlarrEnabled, url: prowlarrURL, apiKey: prowlarrApiKey, hasApiKey: prowlarrHasApiKey)
            try await service.updateProwlarr(config)
            prowlarrPingVersion = try await service.pingProwlarr()
            prowlarrPingResult = true
        } catch let error as APIError {
            prowlarrPingResult = false
            prowlarrErrorMessage = error.errorDescription
        } catch {
            prowlarrPingResult = false
            prowlarrErrorMessage = error.localizedDescription
        }
    }

    func loadProwlarrIndexers() async {
        isLoadingProwlarrIndexers = true
        prowlarrIndexersErrorMessage = nil
        defer { isLoadingProwlarrIndexers = false }
        do {
            prowlarrIndexers = try await service.prowlarrIndexers()
        } catch let error as APIError {
            prowlarrIndexersErrorMessage = error.errorDescription
        } catch {
            prowlarrIndexersErrorMessage = error.localizedDescription
        }
    }

    /// Toggles whether EbookRequest searches this indexer at all — independent of the
    /// category selection and of Prowlarr's own enable switch on it (see `ProwlarrIndexer`).
    func toggleProwlarrIndexerSearch(_ indexer: ProwlarrIndexer) async {
        guard let index = prowlarrIndexers.firstIndex(where: { $0.id == indexer.id }) else { return }
        let newValue = !indexer.searchEnabled
        do {
            let selected = try await service.updateProwlarrIndexerCategories(id: indexer.id, categoryIds: indexer.selectedCategories, searchEnabled: newValue)
            prowlarrIndexers[index] = ProwlarrIndexer(
                id: indexer.id, name: indexer.name, protocolName: indexer.protocolName, enabled: indexer.enabled,
                priority: indexer.priority, availableCategories: indexer.availableCategories,
                selectedCategories: selected, searchEnabled: newValue
            )
        } catch {
            prowlarrIndexersErrorMessage = (error as? APIError)?.errorDescription ?? error.localizedDescription
        }
    }

    /// Empty selection = every category on this indexer (server default), matching the toggle
    /// semantics described in `ProwlarrIndexer`'s doc comment.
    func toggleProwlarrIndexerCategory(_ indexer: ProwlarrIndexer, categoryId: Int) async {
        guard let index = prowlarrIndexers.firstIndex(where: { $0.id == indexer.id }) else { return }
        var categories = indexer.selectedCategories
        if categories.contains(categoryId) {
            categories.removeAll { $0 == categoryId }
        } else {
            categories.append(categoryId)
        }
        do {
            let selected = try await service.updateProwlarrIndexerCategories(id: indexer.id, categoryIds: categories, searchEnabled: indexer.searchEnabled)
            prowlarrIndexers[index] = ProwlarrIndexer(
                id: indexer.id, name: indexer.name, protocolName: indexer.protocolName, enabled: indexer.enabled,
                priority: indexer.priority, availableCategories: indexer.availableCategories,
                selectedCategories: selected, searchEnabled: indexer.searchEnabled
            )
        } catch {
            prowlarrIndexersErrorMessage = (error as? APIError)?.errorDescription ?? error.localizedDescription
        }
    }

    // MARK: Download client

    func loadProwlarrDownloadClients() async {
        isLoadingProwlarrDownloadClients = true
        prowlarrDownloadClientsErrorMessage = nil
        defer { isLoadingProwlarrDownloadClients = false }
        do {
            prowlarrDownloadClients = try await service.prowlarrDownloadClients()
        } catch let error as APIError {
            prowlarrDownloadClientsErrorMessage = error.errorDescription
        } catch {
            prowlarrDownloadClientsErrorMessage = error.localizedDescription
        }
    }

    /// Prefills what Prowlarr itself knows about this client — never the password, which its API
    /// never returns (see `ProwlarrDownloadClient`'s doc comment). Doesn't save on its own, the
    /// admin still reviews/completes the form and taps "Enregistrer".
    func applySuggestedDownloadClient(_ suggestion: ProwlarrDownloadClient) {
        if let type = suggestion.suggestedType, let clientType = DownloadClientConfig.ClientType(rawValue: type) {
            downloadClientType = clientType
        }
        if let url = suggestion.suggestedUrl, !url.isEmpty {
            downloadClientURL = url
        }
        if let username = suggestion.suggestedUsername, !username.isEmpty {
            downloadClientUsername = username
        }
    }

    func saveDownloadClient() async {
        isSavingDownloadClient = true
        downloadClientErrorMessage = nil
        defer { isSavingDownloadClient = false }
        do {
            let config = DownloadClientConfig(
                downloadClientType: downloadClientType.rawValue, url: downloadClientURL,
                downloadClientUsername: downloadClientUsername, password: downloadClientPassword, hasPassword: downloadClientHasPassword,
                fileAccessMode: fileAccessMode.rawValue, fileAccessLocalPath: fileAccessLocalPath,
                fileAccessWebdavUrl: fileAccessWebdavUrl, fileAccessWebdavUsername: fileAccessWebdavUsername,
                fileAccessWebdavBasePath: fileAccessWebdavBasePath,
                apiKey: fileAccessWebdavPassword, hasApiKey: fileAccessWebdavHasPassword
            )
            try await service.updateDownloadClient(config)
        } catch let error as APIError {
            downloadClientErrorMessage = error.errorDescription
        } catch {
            downloadClientErrorMessage = error.localizedDescription
        }
    }

    func testDownloadClient() async {
        isTestingDownloadClient = true
        downloadClientTestResult = nil
        downloadClientErrorMessage = nil
        defer { isTestingDownloadClient = false }
        do {
            await saveDownloadClient()
            downloadClientTestResult = try await service.testDownloadClient()
        } catch let error as APIError {
            downloadClientErrorMessage = error.errorDescription
        } catch {
            downloadClientErrorMessage = error.localizedDescription
        }
    }

    func saveEmailPrefs() async {
        isSavingEmail = true
        emailErrorMessage = nil
        defer { isSavingEmail = false }
        let prefs = EmailNotificationPrefs(
            enabled: emailEnabled, notifyOnNewRequest: emailNotifyNewRequest, notifyOnComplete: emailNotifyComplete,
            notifyOnCancel: emailNotifyCancel, notifyOnComment: emailNotifyComment, notifyOnReport: emailNotifyReport,
            notifyOnNewUser: emailNotifyNewUser, notifyOnDownloadFailed: emailNotifyDownloadFailed
        )
        do {
            try await service.updateEmailPrefs(prefs)
        } catch let error as APIError {
            emailErrorMessage = error.errorDescription
        } catch {
            emailErrorMessage = error.localizedDescription
        }
    }
}
