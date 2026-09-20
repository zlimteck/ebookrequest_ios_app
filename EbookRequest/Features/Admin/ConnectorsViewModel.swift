import Foundation
import Observation

@MainActor
@Observable
final class ConnectorsViewModel {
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

    // Anna's Archive
    var annasEnabled = false
    var annasURL = ""
    var annasLang = ""
    var annasPingResult: Bool?
    var isSavingAnnas = false
    var isPingingAnnas = false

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

    // Google Books
    var googleBooksEnabled = false
    var googleBooksApiKey = ""
    var googleBooksHasApiKey = false
    var googleBooksTestResult: String?
    var isSavingGoogleBooks = false
    var isTestingGoogleBooks = false

    // Hardcover
    var hardcoverEnabled = false
    var hardcoverApiKey = ""
    var hardcoverHasApiKey = false
    var hardcoverTestResult: String?
    var isSavingHardcover = false
    var isTestingHardcover = false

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
    var testEmailRecipient = ""
    var emailProviderTestResult: String?
    var isSavingEmailProvider = false
    var isTestingEmailProvider = false

    // RSS
    var rssEnabled = false
    var rssURL = ""
    var isSavingRSS = false

    // Search cache
    var isClearingSearchCache = false
    var searchCacheClearedCount: Int?

    var isLoading = false
    var errorMessage: String?

    private let service: ConnectorsService
    private let adminService: AdminService

    init(client: APIClient) {
        self.service = ConnectorsService(client: client)
        self.adminService = AdminService(client: client)
    }

    func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            async let valentine = service.valentineConfig()
            async let annas = service.annasArchiveConfig()
            async let email = service.emailPrefs()
            async let nextScan = service.valentineNextScan()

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

            let rssConfig = try await rss
            rssEnabled = rssConfig.enabled
            rssURL = rssConfig.url
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: Google Books

    func saveGoogleBooks() async {
        isSavingGoogleBooks = true
        errorMessage = nil
        defer { isSavingGoogleBooks = false }
        let config = APIKeyConnectorConfig(enabled: googleBooksEnabled, apiKey: googleBooksApiKey, hasApiKey: googleBooksHasApiKey)
        do {
            let updated = try await service.updateGoogleBooks(config)
            googleBooksApiKey = updated.apiKey
            googleBooksHasApiKey = updated.hasApiKey
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func testGoogleBooks() async {
        isTestingGoogleBooks = true
        googleBooksTestResult = nil
        errorMessage = nil
        defer { isTestingGoogleBooks = false }
        do {
            googleBooksTestResult = try await service.testGoogleBooks(apiKey: googleBooksApiKey)
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: Hardcover

    func saveHardcover() async {
        isSavingHardcover = true
        errorMessage = nil
        defer { isSavingHardcover = false }
        let config = APIKeyConnectorConfig(enabled: hardcoverEnabled, apiKey: hardcoverApiKey, hasApiKey: hardcoverHasApiKey)
        do {
            let updated = try await service.updateHardcover(config)
            hardcoverApiKey = updated.apiKey
            hardcoverHasApiKey = updated.hasApiKey
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func testHardcover() async {
        isTestingHardcover = true
        hardcoverTestResult = nil
        errorMessage = nil
        defer { isTestingHardcover = false }
        do {
            hardcoverTestResult = try await service.testHardcover(apiKey: hardcoverApiKey)
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: AI provider

    private var currentAIConfig: AIProviderConfig {
        AIProviderConfig(enabled: aiEnabled, provider: aiProvider, model: aiModel, url: aiURL, apiKey: aiApiKey, hasApiKey: aiHasApiKey,
                         bestsellerAutoGenerate: aiBestsellerAutoGenerate, recommendationsAutoRefresh: aiRecommendationsAutoRefresh)
    }

    func saveAIProvider() async {
        isSavingAI = true
        errorMessage = nil
        defer { isSavingAI = false }
        do {
            let updated = try await service.updateAIProvider(currentAIConfig)
            aiModel = updated.model
            aiURL = updated.url
            aiApiKey = updated.apiKey
            aiHasApiKey = updated.hasApiKey
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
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
        errorMessage = nil
        defer { isTestingAI = false }
        do {
            aiTestResult = try await service.testAIProvider(currentAIConfig)
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: Outbound proxy

    private var currentProxyConfig: ProxyConfig {
        ProxyConfig(enabled: proxyEnabled, url: proxyURL, mode: proxyMode, username: proxyUsername, password: proxyPassword, hasPassword: proxyHasPassword)
    }

    func saveProxy() async {
        isSavingProxy = true
        errorMessage = nil
        defer { isSavingProxy = false }
        do {
            let updated = try await service.updateProxy(currentProxyConfig)
            proxyURL = updated.url
            proxyMode = updated.mode
            proxyUsername = updated.username
            proxyPassword = updated.password
            proxyHasPassword = updated.hasPassword
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func testProxy() async {
        isTestingProxy = true
        proxyTestResult = nil
        errorMessage = nil
        defer { isTestingProxy = false }
        do {
            proxyTestResult = try await service.testProxy(currentProxyConfig)
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: Email provider (SMTP/Resend)

    private var currentEmailProviderConfig: EmailProviderConfig {
        EmailProviderConfig(
            enabled: emailProviderEnabled, provider: emailProvider, smtpHost: smtpHost, smtpPort: smtpPort,
            smtpSecure: smtpSecure, username: emailProviderUsername, fromAddress: fromAddress, fromName: fromName,
            apiKey: emailProviderApiKey, hasApiKey: emailProviderHasApiKey
        )
    }

    func saveEmailProvider() async {
        isSavingEmailProvider = true
        errorMessage = nil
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
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func testEmailProvider() async {
        guard !testEmailRecipient.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        isTestingEmailProvider = true
        emailProviderTestResult = nil
        errorMessage = nil
        defer { isTestingEmailProvider = false }
        do {
            emailProviderTestResult = try await service.testEmailProvider(currentEmailProviderConfig, sendTo: testEmailRecipient)
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: RSS

    func saveRSS() async {
        isSavingRSS = true
        errorMessage = nil
        defer { isSavingRSS = false }
        do {
            let updated = try await service.updateRSS(RSSConfig(enabled: rssEnabled, url: rssURL))
            rssURL = updated.url
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: Search cache

    func clearSearchCache() async {
        isClearingSearchCache = true
        searchCacheClearedCount = nil
        errorMessage = nil
        defer { isClearingSearchCache = false }
        do {
            searchCacheClearedCount = try await adminService.clearSearchCache()
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func saveValentine() async {
        isSavingValentine = true
        errorMessage = nil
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
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func testValentine() async {
        isTestingValentine = true
        valentineTestResult = nil
        errorMessage = nil
        defer { isTestingValentine = false }
        do {
            valentineTestResult = try await service.testValentine(username: valentineUsername, password: valentinePassword)
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func saveAnnasArchive() async {
        isSavingAnnas = true
        errorMessage = nil
        defer { isSavingAnnas = false }
        let config = AnnasArchiveConfig(enabled: annasEnabled, url: annasURL, lang: annasLang.isEmpty ? nil : annasLang)
        do {
            try await service.updateAnnasArchive(config)
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func pingAnnasArchive() async {
        isPingingAnnas = true
        annasPingResult = nil
        errorMessage = nil
        defer { isPingingAnnas = false }
        do {
            annasPingResult = try await service.pingAnnasArchive()
        } catch let error as APIError {
            annasPingResult = false
            errorMessage = error.errorDescription
        } catch {
            annasPingResult = false
            errorMessage = error.localizedDescription
        }
    }

    func saveEmailPrefs() async {
        isSavingEmail = true
        errorMessage = nil
        defer { isSavingEmail = false }
        let prefs = EmailNotificationPrefs(
            enabled: emailEnabled, notifyOnNewRequest: emailNotifyNewRequest, notifyOnComplete: emailNotifyComplete,
            notifyOnCancel: emailNotifyCancel, notifyOnComment: emailNotifyComment, notifyOnReport: emailNotifyReport,
            notifyOnNewUser: emailNotifyNewUser, notifyOnDownloadFailed: emailNotifyDownloadFailed
        )
        do {
            try await service.updateEmailPrefs(prefs)
        } catch let error as APIError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
