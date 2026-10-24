import Foundation
import Observation
import UIKit

@MainActor
@Observable
final class SettingsViewModel {
    var email = ""
    var kindleEmail = ""
    var notificationPreferences = NotificationPreferences()
    var isSavingProfile = false
    var profileSaved = false
    var profileErrorMessage: String?

    var currentPassword = ""
    var newPassword = ""
    var confirmPassword = ""
    var isChangingPassword = false
    var passwordChanged = false
    var passwordErrorMessage: String?

    var isUploadingAvatar = false
    var avatarErrorMessage: String?

    var opdsToken: String?
    var isLoadingOpdsToken = false
    var isRegeneratingOpdsToken = false
    var opdsErrorMessage: String?

    var readingShare: ReadingShareConfig?
    var isLoadingReadingShare = false
    var isUpdatingReadingShare = false
    var readingShareErrorMessage: String?

    var calibreConfig: CalibreConfig?
    var calibreURL = ""
    var calibreUsername = ""
    var calibrePassword = ""
    var calibreShelves: [CalibreShelf] = []
    var calibreApiFlavor = ""
    var calibreApiFlavorSource = "auto"
    var isLoadingCalibre = false
    var isSavingCalibre = false
    var isTestingCalibre = false
    var isSyncingCalibre = false
    var isDiscoveringCalibreShelves = false
    var calibreTestResult: CalibreTestResult?
    var calibreSyncResult: CalibreSyncResult?
    var calibreErrorMessage: String?
    var calibreDiscoverErrorMessage: String?

    var hardcoverConfig: HardcoverConfig?
    var hardcoverEnabled = false
    var hardcoverApiKey = ""
    var isLoadingHardcover = false
    var isSavingHardcover = false
    var isTestingHardcover = false
    var isSyncingHardcoverNow = false
    var isImportingHardcoverLibrary = false
    var isImportingHardcoverAuthors = false
    var hardcoverTestResult: HardcoverTestResult?
    var hardcoverSyncMessage: String?
    var hardcoverImportMessage: String?
    var hardcoverAuthorsImportMessage: String?
    var hardcoverErrorMessage: String?

    private let userService: UserService
    private let calibreService: CalibreService
    private let hardcoverService: HardcoverService
    private let authorsService: AuthorsService
    let client: APIClient

    var isEmailVerified = false
    var showProfileTitle = true
    var isUpdatingProfileTitle = false

    init(client: APIClient, user: User) {
        self.client = client
        self.userService = UserService(client: client)
        self.calibreService = CalibreService(client: client)
        self.hardcoverService = HardcoverService(client: client)
        self.authorsService = AuthorsService(client: client)
        apply(user)
    }

    func apply(_ user: User) {
        email = user.email ?? ""
        kindleEmail = user.kindleEmail ?? ""
        notificationPreferences = user.notificationPreferences ?? NotificationPreferences()
        isEmailVerified = user.emailVerified ?? false
        showProfileTitle = user.showProfileTitle ?? true
    }

    /// Immediate-apply toggle (like `setReadingShareEnabled`), not bundled into `saveProfile()` —
    /// a cosmetic display preference, no reason to make it wait on the "Enregistrer" button.
    @discardableResult
    func setShowProfileTitle(_ value: Bool) async -> User? {
        isUpdatingProfileTitle = true
        defer { isUpdatingProfileTitle = false }
        do {
            let user = try await userService.updateProfile(showProfileTitle: value)
            apply(user)
            return user
        } catch let error as APIError {
            profileErrorMessage = error.errorDescription
        } catch {
            profileErrorMessage = error.localizedDescription
        }
        return nil
    }

    var canEnableKindle: Bool { isEmailVerified }

    func saveProfile() async -> User? {
        isSavingProfile = true
        profileErrorMessage = nil
        profileSaved = false
        defer { isSavingProfile = false }
        do {
            let update = NotificationPreferencesUpdate(
                email: notificationPreferences.email,
                push: notificationPreferences.push,
                kindle: notificationPreferences.kindle
            )
            let user = try await userService.updateProfile(
                email: email.trimmingCharacters(in: .whitespaces),
                kindleEmail: kindleEmail.trimmingCharacters(in: .whitespaces),
                notificationPreferences: update
            )
            apply(user)
            profileSaved = true
            return user
        } catch let error as APIError {
            profileErrorMessage = error.errorDescription
        } catch {
            profileErrorMessage = error.localizedDescription
        }
        return nil
    }

    func changePassword() async {
        guard newPassword == confirmPassword else {
            passwordErrorMessage = "Les mots de passe ne correspondent pas."
            return
        }
        guard newPassword.count >= 8 else {
            passwordErrorMessage = "Le nouveau mot de passe doit contenir au moins 8 caractères."
            return
        }
        isChangingPassword = true
        passwordErrorMessage = nil
        passwordChanged = false
        defer { isChangingPassword = false }
        do {
            try await userService.changePassword(currentPassword: currentPassword, newPassword: newPassword)
            currentPassword = ""
            newPassword = ""
            confirmPassword = ""
            passwordChanged = true
        } catch let error as APIError {
            passwordErrorMessage = error.errorDescription
        } catch {
            passwordErrorMessage = error.localizedDescription
        }
    }

    func uploadAvatar(_ image: UIImage) async -> User? {
        isUploadingAvatar = true
        avatarErrorMessage = nil
        defer { isUploadingAvatar = false }
        guard let data = image.jpegData(compressionQuality: 0.7) else { return nil }
        let base64 = "data:image/jpeg;base64,\(data.base64EncodedString())"
        do {
            _ = try await userService.updateAvatar(base64: base64)
            return try await userService.me()
        } catch let error as APIError {
            avatarErrorMessage = error.errorDescription
        } catch {
            avatarErrorMessage = error.localizedDescription
        }
        return nil
    }

    func removeAvatar() async -> User? {
        isUploadingAvatar = true
        avatarErrorMessage = nil
        defer { isUploadingAvatar = false }
        do {
            _ = try await userService.updateAvatar(base64: nil)
            return try await userService.me()
        } catch let error as APIError {
            avatarErrorMessage = error.errorDescription
        } catch {
            avatarErrorMessage = error.localizedDescription
        }
        return nil
    }

    // MARK: OPDS

    func loadOpdsToken() async {
        guard opdsToken == nil else { return }
        isLoadingOpdsToken = true
        defer { isLoadingOpdsToken = false }
        do {
            opdsToken = try await userService.opdsToken()
        } catch let error as APIError {
            opdsErrorMessage = error.errorDescription
        } catch {
            opdsErrorMessage = error.localizedDescription
        }
    }

    func regenerateOpdsToken() async {
        isRegeneratingOpdsToken = true
        defer { isRegeneratingOpdsToken = false }
        do {
            opdsToken = try await userService.regenerateOpdsToken()
        } catch let error as APIError {
            opdsErrorMessage = error.errorDescription
        } catch {
            opdsErrorMessage = error.localizedDescription
        }
    }

    // MARK: Reading share (public read-only library link, issue #39)

    func loadReadingShare() async {
        guard readingShare == nil else { return }
        isLoadingReadingShare = true
        defer { isLoadingReadingShare = false }
        do {
            readingShare = try await userService.readingShareConfig()
        } catch let error as APIError {
            readingShareErrorMessage = error.errorDescription
        } catch {
            readingShareErrorMessage = error.localizedDescription
        }
    }

    func setReadingShareEnabled(_ enabled: Bool) async {
        isUpdatingReadingShare = true
        readingShareErrorMessage = nil
        defer { isUpdatingReadingShare = false }
        do {
            readingShare = try await userService.updateReadingShare(enabled: enabled)
        } catch let error as APIError {
            readingShareErrorMessage = error.errorDescription
        } catch {
            readingShareErrorMessage = error.localizedDescription
        }
    }

    func setReadingShareIncludeNotes(_ includeNotes: Bool) async {
        isUpdatingReadingShare = true
        readingShareErrorMessage = nil
        defer { isUpdatingReadingShare = false }
        do {
            readingShare = try await userService.updateReadingShare(includeNotes: includeNotes)
        } catch let error as APIError {
            readingShareErrorMessage = error.errorDescription
        } catch {
            readingShareErrorMessage = error.localizedDescription
        }
    }

    /// Revokes the previous link — anyone still holding the old URL loses access immediately.
    func regenerateReadingShareLink() async {
        isUpdatingReadingShare = true
        readingShareErrorMessage = nil
        defer { isUpdatingReadingShare = false }
        do {
            let url = try await userService.regenerateReadingShareLink()
            if let current = readingShare {
                readingShare = ReadingShareConfig(enabled: current.enabled, includeNotes: current.includeNotes, url: url)
            }
        } catch let error as APIError {
            readingShareErrorMessage = error.errorDescription
        } catch {
            readingShareErrorMessage = error.localizedDescription
        }
    }

    // MARK: Calibre

    func loadCalibreConfig() async {
        guard calibreConfig == nil else { return }
        isLoadingCalibre = true
        defer { isLoadingCalibre = false }
        do {
            let config = try await calibreService.config()
            apply(config)
        } catch let error as APIError {
            calibreErrorMessage = error.errorDescription
        } catch {
            calibreErrorMessage = error.localizedDescription
        }
    }

    private func apply(_ config: CalibreConfig) {
        calibreConfig = config
        calibreURL = config.url
        calibreUsername = config.username
        calibreShelves = config.shelves
        calibreApiFlavor = config.apiFlavor
        calibreApiFlavorSource = config.apiFlavorSource
    }

    func addCalibreShelf(_ name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, !calibreShelves.contains(where: { $0.name == trimmed }) else { return }
        calibreShelves.append(CalibreShelf(name: trimmed, isDefault: calibreShelves.isEmpty))
    }

    func removeCalibreShelf(_ name: String) {
        calibreShelves.removeAll { $0.name == name }
    }

    func toggleCalibreShelfDefault(_ name: String) {
        guard let index = calibreShelves.firstIndex(where: { $0.name == name }) else { return }
        calibreShelves[index].isDefault.toggle()
    }

    func setCalibreApiFlavor(_ flavor: String) {
        calibreApiFlavor = flavor
        calibreApiFlavorSource = flavor.isEmpty ? "auto" : "manual"
    }

    func discoverCalibreShelves() async {
        isDiscoveringCalibreShelves = true
        calibreDiscoverErrorMessage = nil
        defer { isDiscoveringCalibreShelves = false }
        do {
            let response = try await calibreService.discoverShelves()
            let existingNames = Set(calibreShelves.map(\.name))
            let toAdd = response.shelves
                .filter { !existingNames.contains($0.name) }
                .map { CalibreShelf(name: $0.name, isDefault: false) }
            calibreShelves.append(contentsOf: toAdd)
            if calibreApiFlavorSource == "auto", let detected = response.detectedFlavor {
                calibreApiFlavor = detected
            }
            if toAdd.isEmpty {
                calibreDiscoverErrorMessage = "Aucune étagère trouvée sur ce serveur."
            }
        } catch let error as APIError {
            calibreDiscoverErrorMessage = error.errorDescription
        } catch {
            calibreDiscoverErrorMessage = error.localizedDescription
        }
    }

    func saveCalibreConfig(enabled: Bool) async {
        isSavingCalibre = true
        calibreErrorMessage = nil
        defer { isSavingCalibre = false }
        do {
            try await calibreService.update(
                enabled: enabled,
                url: calibreURL.trimmingCharacters(in: .whitespaces),
                username: calibreUsername.trimmingCharacters(in: .whitespaces),
                password: calibrePassword.isEmpty ? nil : calibrePassword,
                shelves: calibreShelves,
                apiFlavor: calibreApiFlavor
            )
            calibrePassword = ""
            apply(try await calibreService.config())
        } catch let error as APIError {
            calibreErrorMessage = error.errorDescription
        } catch {
            calibreErrorMessage = error.localizedDescription
        }
    }

    func testCalibreConnection() async {
        isTestingCalibre = true
        calibreErrorMessage = nil
        calibreTestResult = nil
        defer { isTestingCalibre = false }
        do {
            calibreTestResult = try await calibreService.test(
                url: calibreURL.trimmingCharacters(in: .whitespaces),
                username: calibreUsername.trimmingCharacters(in: .whitespaces),
                password: calibrePassword.isEmpty ? nil : calibrePassword
            )
            if let result = calibreTestResult, result.connected, let detected = result.detectedFlavor, calibreApiFlavorSource == "auto" {
                calibreApiFlavor = detected
            }
        } catch let error as APIError {
            calibreErrorMessage = error.errorDescription
        } catch {
            calibreErrorMessage = error.localizedDescription
        }
    }

    func syncCalibre() async {
        isSyncingCalibre = true
        calibreErrorMessage = nil
        calibreSyncResult = nil
        defer { isSyncingCalibre = false }
        do {
            calibreSyncResult = try await calibreService.sync()
            apply(try await calibreService.config())
        } catch let error as APIError {
            calibreErrorMessage = error.errorDescription
        } catch {
            calibreErrorMessage = error.localizedDescription
        }
    }

    // MARK: Hardcover

    func loadHardcoverConfig() async {
        guard hardcoverConfig == nil else { return }
        isLoadingHardcover = true
        defer { isLoadingHardcover = false }
        do {
            apply(try await hardcoverService.config())
        } catch let error as APIError {
            hardcoverErrorMessage = error.errorDescription
        } catch {
            hardcoverErrorMessage = error.localizedDescription
        }
    }

    private func apply(_ config: HardcoverConfig) {
        hardcoverConfig = config
        hardcoverEnabled = config.enabled
        hardcoverApiKey = ""
    }

    func saveHardcoverConfig(enabled: Bool) async {
        isSavingHardcover = true
        hardcoverErrorMessage = nil
        defer { isSavingHardcover = false }
        do {
            let updated = try await hardcoverService.update(
                enabled: enabled,
                apiKey: hardcoverApiKey.isEmpty ? nil : hardcoverApiKey,
                hasApiKey: hardcoverConfig?.hasApiKey ?? false
            )
            apply(updated)
        } catch let error as APIError {
            hardcoverErrorMessage = error.errorDescription
        } catch {
            hardcoverErrorMessage = error.localizedDescription
        }
    }

    func testHardcoverKey() async {
        isTestingHardcover = true
        hardcoverErrorMessage = nil
        hardcoverTestResult = nil
        defer { isTestingHardcover = false }
        do {
            hardcoverTestResult = try await hardcoverService.test(apiKey: hardcoverApiKey.isEmpty ? nil : hardcoverApiKey)
        } catch let error as APIError {
            hardcoverErrorMessage = error.errorDescription
        } catch {
            hardcoverErrorMessage = error.localizedDescription
        }
    }

    func syncHardcoverNow() async {
        isSyncingHardcoverNow = true
        hardcoverErrorMessage = nil
        hardcoverSyncMessage = nil
        defer { isSyncingHardcoverNow = false }
        do {
            hardcoverSyncMessage = try await hardcoverService.syncNow().message
            apply(try await hardcoverService.config())
        } catch let error as APIError {
            hardcoverErrorMessage = error.errorDescription
        } catch {
            hardcoverErrorMessage = error.localizedDescription
        }
    }

    func importHardcoverLibrary() async {
        isImportingHardcoverLibrary = true
        hardcoverErrorMessage = nil
        hardcoverImportMessage = nil
        defer { isImportingHardcoverLibrary = false }
        do {
            hardcoverImportMessage = try await hardcoverService.importLibrary().message
        } catch let error as APIError {
            hardcoverErrorMessage = error.errorDescription
        } catch {
            hardcoverErrorMessage = error.localizedDescription
        }
    }

    /// `POST /api/authors/hardcover/import` — separate from `importHardcoverLibrary()` above
    /// (different server route, imports followed authors rather than reading-library books),
    /// mirrors the web's own "Importer les auteurs suivis" button in the same Hardcover section.
    func importHardcoverAuthors() async {
        isImportingHardcoverAuthors = true
        hardcoverErrorMessage = nil
        hardcoverAuthorsImportMessage = nil
        defer { isImportingHardcoverAuthors = false }
        do {
            hardcoverAuthorsImportMessage = try await authorsService.importFollowedFromHardcover().message
        } catch let error as APIError {
            hardcoverErrorMessage = error.errorDescription
        } catch {
            hardcoverErrorMessage = error.localizedDescription
        }
    }
}
