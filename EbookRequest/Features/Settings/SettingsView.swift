import SwiftUI
import PhotosUI
import UIKit

struct SettingsView: View {
    @Environment(SessionManager.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: SettingsViewModel?
    @State private var isLoggingOut = false
    @State private var isPresentingPhotoPicker = false
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var isPresenting2FASetup = false
    @State private var isPresentingDisable2FA = false
    @State private var disable2FAPassword = ""
    @State private var disable2FAErrorMessage: String?
    @State private var isDisabling2FA = false
    @State private var isOpdsTokenRevealed = false
    @State private var didCopyOpdsToken = false
    @State private var didCopyReadingShareLink = false
    @State private var newCalibreShelfName = ""
    @State private var personalData: PersonalDataViewModel?
    @State private var sharedExport: ShareableFile?
    @State private var isPresentingDeleteAccount = false
    @State private var deleteConfirmation = ""
    @FocusState private var focusedField: Field?

    private enum Field {
        case email, kindleEmail, currentPassword, newPassword, confirmPassword
        case calibreURL, calibreUsername, calibrePassword, newCalibreShelf
        case hardcoverApiKey
    }

    var body: some View {
        ZStack {
            DashboardBackground()

            Group {
                if let viewModel {
                    content(viewModel)
                } else {
                    ProgressView().tint(AppTheme.brand)
                }
            }
        }
        .navigationTitle("Réglages")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Fermer") { dismiss() }
            }
        }
        .task {
            if viewModel == nil, let user = session.currentUser {
                viewModel = SettingsViewModel(client: session.apiClient, user: user)
            }
            if personalData == nil { personalData = PersonalDataViewModel(client: session.apiClient) }
            await viewModel?.loadCalibreConfig()
            await viewModel?.loadHardcoverConfig()
            await viewModel?.loadOpdsToken()
            await viewModel?.loadReadingShare()
        }
        .photosPicker(isPresented: $isPresentingPhotoPicker, selection: $selectedPhoto, matching: .images)
        .onChange(of: selectedPhoto) { _, newValue in
            guard let newValue else { return }
            Task {
                if let data = try? await newValue.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                    if let user = await viewModel?.uploadAvatar(image) {
                        await session.refreshCurrentUser()
                        viewModel?.apply(user)
                    }
                }
                selectedPhoto = nil
            }
        }
        .sheet(isPresented: $isPresenting2FASetup) {
            NavigationStack {
                TwoFactorSetupView(client: session.apiClient) {
                    Task { await session.refreshCurrentUser() }
                }
            }
        }
        .sheet(item: $sharedExport) { file in
            ActivityShareSheet(items: [file.url])
        }
        .alert("Supprimer mon compte", isPresented: $isPresentingDeleteAccount) {
            TextField("confirme", text: $deleteConfirmation)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            Button("Annuler", role: .cancel) { deleteConfirmation = "" }
            Button("Supprimer", role: .destructive) {
                Task {
                    if await personalData?.deleteAccount(confirmation: deleteConfirmation) == true {
                        await session.logout()
                    }
                    deleteConfirmation = ""
                }
            }
        } message: {
            Text("Toutes vos demandes, votre bibliothèque et vos sessions seront supprimées définitivement. Tapez « confirme » pour valider.")
        }
        .alert("Désactiver la double authentification", isPresented: $isPresentingDisable2FA) {
            SecureField("Mot de passe", text: $disable2FAPassword)
            Button("Annuler", role: .cancel) { disable2FAPassword = "" }
            Button("Désactiver", role: .destructive) {
                Task { await disable2FA() }
            }
        } message: {
            Text("Entrez votre mot de passe pour confirmer.")
        }
    }

    @ViewBuilder
    private func content(_ viewModel: SettingsViewModel) -> some View {
        @Bindable var viewModel = viewModel

        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                avatarSection(viewModel)
                accountSection(viewModel)
                securitySection(viewModel)
                notificationsSection(viewModel)
                kindleSection(viewModel)
                calibreSection(viewModel)
                hardcoverSection(viewModel)
                opdsSection(viewModel)
                readingShareSection(viewModel)
                siriCommandsLink
                downloadsCacheLink
                personalDataSection
                applicationLink
                serverSection
            }
            .padding(20)
        }
    }

    // MARK: Avatar

    private func avatarSection(_ viewModel: SettingsViewModel) -> some View {
        HStack(spacing: 16) {
            ZStack(alignment: .bottomTrailing) {
                ZStack {
                    Circle().fill(AppTheme.brand.opacity(0.25)).frame(width: 64, height: 64)
                    if let user = session.currentUser, let data = user.avatarImageData, let uiImage = UIImage(data: data) {
                        Image(uiImage: uiImage)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(width: 64, height: 64)
                            .clipShape(Circle())
                    } else {
                        Image(systemName: "person.fill").foregroundStyle(AppTheme.brand)
                    }
                    if viewModel.isUploadingAvatar {
                        Circle().fill(Color.black.opacity(0.4)).frame(width: 64, height: 64)
                        ProgressView().tint(AppTheme.brand)
                    }
                }

                Menu {
                    Button {
                        isPresentingPhotoPicker = true
                    } label: {
                        Label("Changer la photo", systemImage: "photo")
                    }
                    if session.currentUser?.avatar?.isEmpty == false {
                        Button(role: .destructive) {
                            Task {
                                if let user = await viewModel.removeAvatar() {
                                    await session.refreshCurrentUser()
                                    viewModel.apply(user)
                                }
                            }
                        } label: {
                            Label("Retirer la photo", systemImage: "trash")
                        }
                    }
                } label: {
                    Image(systemName: "pencil.circle.fill")
                        .font(.title3)
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(.white, AppTheme.brand)
                        .background(Circle().fill(AppTheme.backgroundBottom))
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                if let user = session.currentUser {
                    Text(user.username).font(.headline).foregroundStyle(AppTheme.textPrimary)
                }
                if let error = viewModel.avatarErrorMessage {
                    Text(error).font(.caption2).foregroundStyle(AppTheme.statusRed)
                }
            }

            Spacer()
        }
        .dashboardCard()
    }

    // MARK: Account

    private func accountSection(_ viewModel: SettingsViewModel) -> some View {
        @Bindable var viewModel = viewModel

        return VStack(alignment: .leading, spacing: 16) {
            sectionTitle("Compte", systemImage: "person.crop.circle")

            settingsField(title: "Email", text: $viewModel.email, placeholder: "email@exemple.fr", field: .email, keyboard: .emailAddress)

            Divider().overlay(AppTheme.cardBorder)

            Toggle("Afficher mon titre sur le profil", isOn: Binding(
                get: { viewModel.showProfileTitle },
                set: { newValue in
                    Task {
                        await viewModel.setShowProfileTitle(newValue)
                        await session.refreshCurrentUser()
                    }
                }
            ))
            .tint(AppTheme.brand)
            .foregroundStyle(AppTheme.textPrimary)
            .disabled(viewModel.isUpdatingProfileTitle)
            Text("Le palier de succès le plus prestigieux débloqué, affiché à côté de votre pseudo.")
                .font(.caption2)
                .foregroundStyle(AppTheme.textTertiary)

            if let error = viewModel.profileErrorMessage {
                Text(error).font(.caption).foregroundStyle(AppTheme.statusRed)
            }
            if viewModel.profileSaved {
                Text("Enregistré.").font(.caption).foregroundStyle(AppTheme.statusGreen)
            }

            saveProfileButton(viewModel)
        }
        .dashboardCard()
    }

    // MARK: Kindle

    private func kindleSection(_ viewModel: SettingsViewModel) -> some View {
        @Bindable var viewModel = viewModel

        return VStack(alignment: .leading, spacing: 16) {
            sectionTitle("Kindle", systemImage: "envelope")

            settingsField(title: "Email Kindle", text: $viewModel.kindleEmail, placeholder: "nom@kindle.com", field: .kindleEmail, keyboard: .emailAddress)

            Divider().overlay(AppTheme.cardBorder)

            Toggle("Envoi automatique vers Kindle", isOn: $viewModel.notificationPreferences.kindle.enabled)
                .tint(AppTheme.brand)
                .foregroundStyle(viewModel.canEnableKindle ? AppTheme.textPrimary : AppTheme.textTertiary)
                .disabled(!viewModel.canEnableKindle)

            if !viewModel.canEnableKindle {
                Text("Un email vérifié est requis pour activer la livraison Kindle.")
                    .font(.caption2)
                    .foregroundStyle(AppTheme.textTertiary)
            }

            saveProfileButton(viewModel)
        }
        .dashboardCard()
    }

    // MARK: Calibre

    private func calibreSection(_ viewModel: SettingsViewModel) -> some View {
        @Bindable var viewModel = viewModel

        return VStack(alignment: .leading, spacing: 16) {
            HStack {
                sectionTitle("Étagère Calibre", systemImage: "books.vertical")
                Spacer()
                if viewModel.isLoadingCalibre {
                    ProgressView().tint(AppTheme.brand)
                } else {
                    Toggle("", isOn: Binding(
                        get: { viewModel.calibreConfig?.enabled ?? false },
                        set: { newValue in Task { await viewModel.saveCalibreConfig(enabled: newValue) } }
                    ))
                    .labelsHidden()
                    .tint(AppTheme.brand)
                }
            }

            Text("Envoie automatiquement vos livres complétés vers votre instance Calibre-Web.")
                .font(.caption2)
                .foregroundStyle(AppTheme.textTertiary)

            settingsField(title: "URL", text: $viewModel.calibreURL, placeholder: "https://calibre.exemple.fr", field: .calibreURL, keyboard: .URL)
            settingsField(title: "Identifiant", text: $viewModel.calibreUsername, placeholder: "utilisateur", field: .calibreUsername)

            VStack(alignment: .leading, spacing: 6) {
                Text("Mot de passe").font(.caption).foregroundStyle(AppTheme.textSecondary)
                SecureField(viewModel.calibreConfig?.hasPassword == true ? "Inchangé" : "Mot de passe", text: $viewModel.calibrePassword)
                    .foregroundStyle(AppTheme.textPrimary)
                    .textFieldStyle(.plain)
                    .focused($focusedField, equals: .calibrePassword)
            }

            calibreFlavorPicker(viewModel)

            Divider().overlay(AppTheme.cardBorder)

            calibreShelvesEditor(viewModel)

            if viewModel.calibreTestResult != nil || viewModel.calibreSyncResult != nil || viewModel.calibreErrorMessage != nil || viewModel.calibreConfig?.lastSync != nil {
                Divider().overlay(AppTheme.cardBorder)
            }

            if let result = viewModel.calibreTestResult {
                VStack(alignment: .leading, spacing: 4) {
                    Label(
                        result.connected
                            ? (result.uploadAllowed == false ? "Connecté, mais l'upload n'est pas autorisé" : "Connexion réussie")
                            : (result.error ?? "Échec de la connexion"),
                        systemImage: result.connected
                            ? (result.uploadAllowed == false ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                            : "xmark.circle.fill"
                    )
                    .font(.caption)
                    .foregroundStyle(result.connected ? (result.uploadAllowed == false ? AppTheme.statusOrange : AppTheme.statusGreen) : AppTheme.statusRed)

                    if let warning = result.warning {
                        Text(warning).font(.caption2).foregroundStyle(AppTheme.textTertiary)
                    }
                }
            }

            if let sync = viewModel.calibreSyncResult {
                // The real push/fail/skip outcome is computed in the background and arrives
                // later as a push notification — this response only confirms it started.
                Text(sync.message ?? "Synchronisation démarrée pour \(sync.total) livre(s). Tu seras notifié une fois terminée.")
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
            }

            if let errorMessage = viewModel.calibreErrorMessage {
                Text(errorMessage).font(.caption).foregroundStyle(AppTheme.statusRed)
            }

            if let lastSync = viewModel.calibreConfig?.lastSync {
                Text("Dernière synchronisation : \(lastSync.formatted(date: .abbreviated, time: .shortened))")
                    .font(.caption2)
                    .foregroundStyle(AppTheme.textTertiary)
            }

            Divider().overlay(AppTheme.cardBorder)

            HStack(spacing: 10) {
                Button {
                    Task { await viewModel.testCalibreConnection() }
                } label: {
                    if viewModel.isTestingCalibre {
                        ProgressView().tint(AppTheme.brand)
                    } else {
                        Text("Tester")
                    }
                }
                .tint(AppTheme.brand)
                .disabled(viewModel.isTestingCalibre || viewModel.calibreURL.isEmpty)

                Button {
                    Task { await viewModel.syncCalibre() }
                } label: {
                    if viewModel.isSyncingCalibre {
                        ProgressView().tint(AppTheme.brand)
                    } else {
                        Text("Synchroniser")
                    }
                }
                .tint(AppTheme.brand)
                .disabled(viewModel.isSyncingCalibre || viewModel.calibreConfig?.enabled != true)

                Spacer()
            }

            Button {
                Task { await viewModel.saveCalibreConfig(enabled: viewModel.calibreConfig?.enabled ?? false) }
            } label: {
                if viewModel.isSavingCalibre {
                    ProgressView().tint(.white).frame(maxWidth: .infinity)
                } else {
                    Text("Enregistrer").frame(maxWidth: .infinity)
                }
            }
            .buttonStyle(.borderedProminent)
            .tint(AppTheme.brand)
            .disabled(viewModel.isSavingCalibre)
        }
        .dashboardCard()
    }

    // MARK: Hardcover

    private func hardcoverSection(_ viewModel: SettingsViewModel) -> some View {
        @Bindable var viewModel = viewModel

        return VStack(alignment: .leading, spacing: 16) {
            HStack {
                sectionTitle("Hardcover", systemImage: "book.closed")
                Spacer()
                if viewModel.isLoadingHardcover {
                    ProgressView().tint(AppTheme.brand)
                } else {
                    Toggle("", isOn: Binding(
                        get: { viewModel.hardcoverConfig?.enabled ?? false },
                        set: { newValue in Task { await viewModel.saveHardcoverConfig(enabled: newValue) } }
                    ))
                    .labelsHidden()
                    .tint(AppTheme.brand)
                }
            }

            Text("Synchronise le statut et la note de vos livres avec votre bibliothèque Hardcover.")
                .font(.caption2)
                .foregroundStyle(AppTheme.textTertiary)

            VStack(alignment: .leading, spacing: 6) {
                Text("Clé API").font(.caption).foregroundStyle(AppTheme.textSecondary)
                SecureField(viewModel.hardcoverConfig?.hasApiKey == true ? "Inchangée" : "Clé API Hardcover", text: $viewModel.hardcoverApiKey)
                    .foregroundStyle(AppTheme.textPrimary)
                    .textFieldStyle(.plain)
                    .focused($focusedField, equals: .hardcoverApiKey)
            }

            if viewModel.hardcoverTestResult != nil || viewModel.hardcoverSyncMessage != nil || viewModel.hardcoverImportMessage != nil || viewModel.hardcoverAuthorsImportMessage != nil || viewModel.hardcoverErrorMessage != nil {
                Divider().overlay(AppTheme.cardBorder)
            }

            if let result = viewModel.hardcoverTestResult {
                Label(result.message ?? (result.success ? "Clé valide" : "Clé invalide"), systemImage: result.success ? "checkmark.circle.fill" : "xmark.circle.fill")
                    .font(.caption)
                    .foregroundStyle(result.success ? AppTheme.statusGreen : AppTheme.statusRed)
            }

            if let message = viewModel.hardcoverSyncMessage {
                Text(message).font(.caption).foregroundStyle(AppTheme.textSecondary)
            }

            if let message = viewModel.hardcoverImportMessage {
                Text(message).font(.caption).foregroundStyle(AppTheme.textSecondary)
            }

            if let message = viewModel.hardcoverAuthorsImportMessage {
                Text(message).font(.caption).foregroundStyle(AppTheme.textSecondary)
            }

            if let errorMessage = viewModel.hardcoverErrorMessage {
                Text(errorMessage).font(.caption).foregroundStyle(AppTheme.statusRed)
            }

            if let lastSync = viewModel.hardcoverConfig?.lastSync {
                Text("Dernière synchronisation : \(lastSync.formatted(date: .abbreviated, time: .shortened))")
                    .font(.caption2)
                    .foregroundStyle(AppTheme.textTertiary)
            }

            Divider().overlay(AppTheme.cardBorder)

            HStack(spacing: 10) {
                Button {
                    Task { await viewModel.testHardcoverKey() }
                } label: {
                    if viewModel.isTestingHardcover {
                        ProgressView().tint(AppTheme.brand)
                    } else {
                        Text("Tester")
                    }
                }
                .tint(AppTheme.brand)
                .disabled(viewModel.isTestingHardcover || (viewModel.hardcoverApiKey.isEmpty && viewModel.hardcoverConfig?.hasApiKey != true))

                Button {
                    Task { await viewModel.syncHardcoverNow() }
                } label: {
                    if viewModel.isSyncingHardcoverNow {
                        ProgressView().tint(AppTheme.brand)
                    } else {
                        Text("Synchroniser")
                    }
                }
                .tint(AppTheme.brand)
                .disabled(viewModel.isSyncingHardcoverNow || viewModel.hardcoverConfig?.enabled != true)

                Spacer()
            }

            HStack(spacing: 10) {
                Button {
                    Task { await viewModel.importHardcoverLibrary() }
                } label: {
                    if viewModel.isImportingHardcoverLibrary {
                        ProgressView().tint(AppTheme.brand)
                    } else {
                        Text("Importer les livres")
                    }
                }
                .tint(AppTheme.brand)
                .disabled(viewModel.isImportingHardcoverLibrary || viewModel.hardcoverConfig?.enabled != true)

                Button {
                    Task { await viewModel.importHardcoverAuthors() }
                } label: {
                    if viewModel.isImportingHardcoverAuthors {
                        ProgressView().tint(AppTheme.brand)
                    } else {
                        Text("Importer les auteurs")
                    }
                }
                .tint(AppTheme.brand)
                .disabled(viewModel.isImportingHardcoverAuthors || viewModel.hardcoverConfig?.enabled != true)

                Spacer()
            }

            Button {
                Task { await viewModel.saveHardcoverConfig(enabled: viewModel.hardcoverConfig?.enabled ?? false) }
            } label: {
                if viewModel.isSavingHardcover {
                    ProgressView().tint(.white).frame(maxWidth: .infinity)
                } else {
                    Text("Enregistrer").frame(maxWidth: .infinity)
                }
            }
            .buttonStyle(.borderedProminent)
            .tint(AppTheme.brand)
            .disabled(viewModel.isSavingHardcover)
        }
        .dashboardCard()
    }

    private func calibreFlavorPicker(_ viewModel: SettingsViewModel) -> some View {
        @Bindable var viewModel = viewModel

        return VStack(alignment: .leading, spacing: 6) {
            Text("Version de l'API").font(.caption).foregroundStyle(AppTheme.textSecondary)
            Menu {
                Button("Automatique") { viewModel.setCalibreApiFlavor("") }
                Button("Forcer : Calibre-Web-NextGen") { viewModel.setCalibreApiFlavor("nextgen") }
                Button("Forcer : Calibre-Web / Automated classique") { viewModel.setCalibreApiFlavor("classic") }
            } label: {
                HStack {
                    Text(calibreFlavorLabel(viewModel))
                        .foregroundStyle(AppTheme.textPrimary)
                    Spacer()
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption2)
                        .foregroundStyle(AppTheme.textTertiary)
                }
            }
        }
    }

    private func calibreFlavorLabel(_ viewModel: SettingsViewModel) -> String {
        if viewModel.calibreApiFlavorSource == "auto" {
            guard !viewModel.calibreApiFlavor.isEmpty else { return "Automatique" }
            return "Auto-détecté (\(viewModel.calibreApiFlavor == "nextgen" ? "NextGen" : "Classique"))"
        }
        return viewModel.calibreApiFlavor == "nextgen" ? "Forcé : NextGen" : "Forcé : Classique"
    }

    private func calibreShelvesEditor(_ viewModel: SettingsViewModel) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Étagères").font(.caption).foregroundStyle(AppTheme.textSecondary)

            if !viewModel.calibreShelves.isEmpty {
                // Wrapping pill chips read as a distinct "list of tags" — plain rows blended
                // into the rest of the form and made this the most cluttered part of the
                // section, especially once test/sync results stacked up right below.
                FlowLayout(spacing: 8) {
                    ForEach(viewModel.calibreShelves) { shelf in
                        calibreShelfChip(shelf, viewModel: viewModel)
                    }
                }
            }

            HStack(spacing: 10) {
                TextField("Nouvelle étagère", text: $newCalibreShelfName)
                    .foregroundStyle(AppTheme.textPrimary)
                    .textFieldStyle(.plain)
                    .autocorrectionDisabled()
                    .focused($focusedField, equals: .newCalibreShelf)
                    .onSubmit { addCalibreShelf(viewModel) }
                settingsPillButton("Ajouter", tint: AppTheme.brand) {
                    addCalibreShelf(viewModel)
                }
                .disabled(newCalibreShelfName.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(AppTheme.pillFill, in: .rect(cornerRadius: 12))

            Button {
                Task { await viewModel.discoverCalibreShelves() }
            } label: {
                if viewModel.isDiscoveringCalibreShelves {
                    ProgressView().tint(AppTheme.brand)
                } else {
                    Label("Découvrir les étagères existantes sur le serveur", systemImage: "magnifyingglass")
                }
            }
            .font(.caption)
            .tint(AppTheme.brand)
            .disabled(viewModel.isDiscoveringCalibreShelves || viewModel.calibreURL.isEmpty || viewModel.calibreUsername.isEmpty)

            if let error = viewModel.calibreDiscoverErrorMessage {
                Text(error).font(.caption2).foregroundStyle(AppTheme.statusRed)
            }
        }
    }

    private func calibreShelfChip(_ shelf: CalibreShelf, viewModel: SettingsViewModel) -> some View {
        HStack(spacing: 6) {
            Button {
                viewModel.toggleCalibreShelfDefault(shelf.name)
            } label: {
                Image(systemName: shelf.isDefault ? "star.fill" : "star")
                    .foregroundStyle(shelf.isDefault ? AppTheme.brand : AppTheme.textTertiary)
            }
            .buttonStyle(.plain)

            Text(shelf.name).foregroundStyle(AppTheme.textPrimary)

            Button {
                viewModel.removeCalibreShelf(shelf.name)
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(AppTheme.textTertiary)
            }
            .buttonStyle(.plain)
        }
        .font(.caption)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(AppTheme.pillFill, in: .capsule)
        .overlay(Capsule().stroke(AppTheme.cardBorder, lineWidth: 1))
    }

    private func addCalibreShelf(_ viewModel: SettingsViewModel) {
        viewModel.addCalibreShelf(newCalibreShelfName)
        newCalibreShelfName = ""
    }

    // MARK: OPDS

    private func opdsSection(_ viewModel: SettingsViewModel) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Catalogue OPDS", systemImage: "antenna.radiowaves.left.and.right")

            if let token = viewModel.opdsToken {
                Text(isOpdsTokenRevealed ? token : String(repeating: "•", count: 12))
                    .font(.system(.footnote, design: .monospaced))
                    .foregroundStyle(AppTheme.textSecondary)

                HStack(spacing: 10) {
                    settingsPillButton(isOpdsTokenRevealed ? "Masquer" : "Afficher", tint: AppTheme.brand, fullWidth: true) {
                        isOpdsTokenRevealed.toggle()
                    }
                    settingsPillButton(didCopyOpdsToken ? "Copié" : "Copier", tint: AppTheme.brand, fullWidth: true) {
                        UIPasteboard.general.string = token
                        didCopyOpdsToken = true
                    }
                    settingsPillButton("Régénérer", tint: AppTheme.statusRed, fullWidth: true) {
                        Task {
                            isOpdsTokenRevealed = false
                            didCopyOpdsToken = false
                            await viewModel.regenerateOpdsToken()
                        }
                    }
                    .disabled(viewModel.isRegeneratingOpdsToken)
                }
            } else if viewModel.isLoadingOpdsToken {
                ProgressView().tint(AppTheme.brand)
            }

            if let errorMessage = viewModel.opdsErrorMessage {
                Text(errorMessage).font(.caption).foregroundStyle(AppTheme.statusRed)
            }

            Text("Utilisez ce jeton pour accéder à votre bibliothèque depuis KOReader, Calibre ou toute application compatible OPDS 1.2.")
                .font(.caption2)
                .foregroundStyle(AppTheme.textTertiary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .dashboardCard()
    }

    // MARK: Reading share (public read-only library link, issue #39)

    private func readingShareSection(_ viewModel: SettingsViewModel) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Bibliothèque publique", systemImage: "globe")

            if let readingShare = viewModel.readingShare {
                Toggle("Partager ma bibliothèque via un lien public", isOn: Binding(
                    get: { readingShare.enabled },
                    set: { newValue in Task { await viewModel.setReadingShareEnabled(newValue) } }
                ))
                .tint(AppTheme.brand)
                .foregroundStyle(AppTheme.textPrimary)
                .disabled(viewModel.isUpdatingReadingShare)
                Text("Toute la bibliothèque devient visible en lecture seule, sans compte requis.")
                    .font(.caption2)
                    .foregroundStyle(AppTheme.textTertiary)

                if readingShare.enabled {
                    Divider().overlay(AppTheme.cardBorder)

                    Toggle("Inclure mes notes et avis", isOn: Binding(
                        get: { readingShare.includeNotes },
                        set: { newValue in Task { await viewModel.setReadingShareIncludeNotes(newValue) } }
                    ))
                    .tint(AppTheme.brand)
                    .foregroundStyle(AppTheme.textPrimary)
                    .disabled(viewModel.isUpdatingReadingShare)
                    Text("Notes étoiles et notes libres visibles publiquement.")
                        .font(.caption2)
                        .foregroundStyle(AppTheme.textTertiary)

                    if let url = readingShare.url {
                        Text(url)
                            .font(.system(.footnote, design: .monospaced))
                            .foregroundStyle(AppTheme.textSecondary)
                            .lineLimit(1)
                            .truncationMode(.middle)

                        HStack(spacing: 10) {
                            settingsPillButton(didCopyReadingShareLink ? "Copié" : "Copier", tint: AppTheme.brand, fullWidth: true) {
                                UIPasteboard.general.string = url
                                didCopyReadingShareLink = true
                            }
                            if let shareURL = URL(string: url) {
                                ShareLink(item: shareURL) {
                                    Text("Partager")
                                        .font(.caption.weight(.semibold))
                                        .frame(maxWidth: .infinity)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 7)
                                        .foregroundStyle(.white)
                                        .background(Capsule().fill(AppTheme.brand))
                                }
                                .buttonStyle(.plain)
                            }
                            settingsPillButton("Régénérer", tint: AppTheme.statusRed, fullWidth: true) {
                                Task {
                                    didCopyReadingShareLink = false
                                    await viewModel.regenerateReadingShareLink()
                                }
                            }
                            .disabled(viewModel.isUpdatingReadingShare)
                        }
                        Text("Régénérer révoque l'ancien lien : quiconque le détient perd l'accès immédiatement.")
                            .font(.caption2)
                            .foregroundStyle(AppTheme.textTertiary)
                    } else if viewModel.isUpdatingReadingShare {
                        ProgressView().tint(AppTheme.brand)
                    }
                }
            } else if viewModel.isLoadingReadingShare {
                ProgressView().tint(AppTheme.brand)
            }

            if let errorMessage = viewModel.readingShareErrorMessage {
                Text(errorMessage).font(.caption).foregroundStyle(AppTheme.statusRed)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .dashboardCard()
    }

    // MARK: Notifications

    private func notificationsSection(_ viewModel: SettingsViewModel) -> some View {
        @Bindable var viewModel = viewModel

        return VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Notifications", systemImage: "bell")

            Toggle("Notifications push", isOn: $viewModel.notificationPreferences.push.enabled)
                .tint(AppTheme.brand)
                .foregroundStyle(AppTheme.textPrimary)
                .onChange(of: viewModel.notificationPreferences.push.enabled) { _, isEnabled in
                    if isEnabled {
                        Task { await session.requestPushAuthorizationIfNeeded() }
                        BackgroundRefreshService.scheduleNext()
                    } else {
                        Task { await session.disableRemotePush() }
                        BackgroundRefreshService.cancelScheduled()
                    }
                }
            Text("Notifications en temps réel si le serveur les prend en charge ; sinon l'app vérifie périodiquement en arrière-plan et notifie localement.")
                .font(.caption2)
                .foregroundStyle(AppTheme.textTertiary)

            Divider().overlay(AppTheme.cardBorder)

            Toggle("Notifications par email", isOn: $viewModel.notificationPreferences.email.enabled)
                .tint(AppTheme.brand)
                .foregroundStyle(AppTheme.textPrimary)

            if viewModel.notificationPreferences.email.enabled {
                Group {
                    Toggle("Demande complétée", isOn: $viewModel.notificationPreferences.email.bookCompleted)
                    Toggle("Demande annulée", isOn: $viewModel.notificationPreferences.email.bookCanceled)
                    Toggle("Commentaire admin", isOn: $viewModel.notificationPreferences.email.adminComment)
                    Toggle("Alerte de connexion", isOn: $viewModel.notificationPreferences.email.loginAlert)
                    Toggle("Date de sortie atteinte", isOn: $viewModel.notificationPreferences.email.bookReleased)
                }
                .tint(AppTheme.brand)
                .foregroundStyle(AppTheme.textSecondary)
                .padding(.leading, 12)
            }

            saveProfileButton(viewModel)
        }
        .dashboardCard()
    }

    /// A distinct icon per section (tinted `AppTheme.brand`, separate from the title's own
    /// `textPrimary` color) — every section here now has one, rather than only "Catalogue
    /// OPDS" standing out as the sole section with one.
    private func sectionTitle(_ title: String, systemImage: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: systemImage).foregroundStyle(AppTheme.brand)
            Text(title).foregroundStyle(AppTheme.textPrimary)
        }
        .font(.subheadline.weight(.semibold))
    }

    private func saveProfileButton(_ viewModel: SettingsViewModel) -> some View {
        Button {
            Task { await viewModel.saveProfile() }
        } label: {
            if viewModel.isSavingProfile {
                ProgressView().tint(.white).frame(maxWidth: .infinity)
            } else {
                Text("Enregistrer").frame(maxWidth: .infinity)
            }
        }
        .buttonStyle(.borderedProminent)
        .tint(AppTheme.brand)
        .disabled(viewModel.isSavingProfile)
    }

    // MARK: Security

    private func securitySection(_ viewModel: SettingsViewModel) -> some View {
        @Bindable var viewModel = viewModel

        return VStack(alignment: .leading, spacing: 16) {
            sectionTitle("Sécurité", systemImage: "lock.shield")

            VStack(alignment: .leading, spacing: 10) {
                settingsSecureField(title: "Mot de passe actuel", text: $viewModel.currentPassword, field: .currentPassword)
                settingsSecureField(title: "Nouveau mot de passe", text: $viewModel.newPassword, field: .newPassword)
                settingsSecureField(title: "Confirmer le nouveau mot de passe", text: $viewModel.confirmPassword, field: .confirmPassword)
            }

            if let error = viewModel.passwordErrorMessage {
                Text(error).font(.caption).foregroundStyle(AppTheme.statusRed)
            }
            if viewModel.passwordChanged {
                Text("Mot de passe modifié.").font(.caption).foregroundStyle(AppTheme.statusGreen)
            }

            Button {
                Task { await viewModel.changePassword() }
            } label: {
                if viewModel.isChangingPassword {
                    ProgressView().tint(.white).frame(maxWidth: .infinity)
                } else {
                    Text("Changer le mot de passe").frame(maxWidth: .infinity)
                }
            }
            .buttonStyle(.borderedProminent)
            .tint(AppTheme.brand)
            .disabled(viewModel.isChangingPassword || viewModel.currentPassword.isEmpty || viewModel.newPassword.isEmpty)

            Divider().overlay(AppTheme.cardBorder)

            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Double authentification").foregroundStyle(AppTheme.textPrimary)
                    Spacer()
                    Text(session.currentUser?.twoFactor?.enabled == true ? "Activée" : "Désactivée")
                        .font(.caption)
                        .foregroundStyle(session.currentUser?.twoFactor?.enabled == true ? AppTheme.statusGreen : AppTheme.textSecondary)
                }
                if session.currentUser?.twoFactor?.enabled == true {
                    Button {
                        isPresentingDisable2FA = true
                    } label: {
                        Text("Désactiver").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(AppTheme.statusRed)
                } else {
                    Button {
                        isPresenting2FASetup = true
                    } label: {
                        Text("Activer").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(AppTheme.brand)
                }
            }

            Divider().overlay(AppTheme.cardBorder)

            NavigationLink {
                SessionsView()
            } label: {
                HStack {
                    Text("Sessions actives").foregroundStyle(AppTheme.textPrimary)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppTheme.textTertiary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Divider().overlay(AppTheme.cardBorder)

            NavigationLink {
                PasskeysView()
            } label: {
                HStack {
                    Text("Passkeys").foregroundStyle(AppTheme.textPrimary)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppTheme.textTertiary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .dashboardCard()
    }

    private func disable2FA() async {
        guard let viewModel else { return }
        isDisabling2FA = true
        defer { isDisabling2FA = false }
        do {
            let service = TwoFactorService(client: viewModel.client)
            try await service.disable(password: disable2FAPassword)
            disable2FAPassword = ""
            await session.refreshCurrentUser()
        } catch let error as APIError {
            disable2FAErrorMessage = error.errorDescription
        } catch {
            disable2FAErrorMessage = error.localizedDescription
        }
    }

    // MARK: Personal data

    private var personalDataSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            sectionTitle("Mes données", systemImage: "square.and.arrow.up")

            Text("Exportez vos données personnelles ou votre bibliothèque de lecture.")
                .font(.caption2)
                .foregroundStyle(AppTheme.textTertiary)

            HStack(spacing: 10) {
                Button {
                    Task { await exportAndShare(.accountJSON) }
                } label: {
                    Text("Données (JSON)")
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
                .tint(AppTheme.brand)

                Button {
                    Task { await exportAndShare(.readingLibraryCSV) }
                } label: {
                    Text("Bibliothèque (CSV)")
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
                .tint(AppTheme.brand)

                if personalData?.isExporting == true {
                    ProgressView().tint(AppTheme.brand)
                }
                Spacer()
            }
            .disabled(personalData?.isExporting == true)

            if let error = personalData?.errorMessage {
                Text(error).font(.caption).foregroundStyle(AppTheme.statusRed)
            }

            if session.currentUser?.isAdmin != true {
                Divider().overlay(AppTheme.cardBorder)

                Button(role: .destructive) {
                    isPresentingDeleteAccount = true
                } label: {
                    if personalData?.isDeleting == true {
                        ProgressView().tint(AppTheme.statusRed)
                    } else {
                        Label("Supprimer mon compte", systemImage: "person.crop.circle.badge.minus")
                    }
                }
                .tint(AppTheme.statusRed)
                .disabled(personalData?.isDeleting == true)
            }
        }
        .dashboardCard()
    }

    private func exportAndShare(_ kind: DataExportService.Kind) async {
        await personalData?.export(kind)
        if let url = personalData?.exportedFileURL {
            sharedExport = ShareableFile(url: url)
        }
    }

    // MARK: Server

    private var serverSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Serveur", systemImage: "server.rack")

            Button(role: .destructive) {
                Task {
                    isLoggingOut = true
                    await session.logout()
                    isLoggingOut = false
                }
            } label: {
                if isLoggingOut {
                    ProgressView().tint(.white).frame(maxWidth: .infinity)
                } else {
                    Label("Se déconnecter", systemImage: "rectangle.portrait.and.arrow.right")
                        .frame(maxWidth: .infinity)
                }
            }
            .buttonStyle(.borderedProminent)
            .tint(AppTheme.statusRed)
        }
        .dashboardCard()
    }

    // MARK: Application (submenu)

    private var applicationLink: some View {
        NavigationLink {
            AppSettingsView()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "app.badge")
                    .font(.body.weight(.medium))
                    .foregroundStyle(AppTheme.brand)
                    .frame(width: 24)
                Text("Application")
                    .foregroundStyle(AppTheme.textPrimary)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppTheme.textTertiary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .dashboardCard(cornerRadius: 18, padding: 16)
    }

    private var downloadsCacheLink: some View {
        NavigationLink {
            DownloadsCacheView()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "internaldrive")
                    .font(.body.weight(.medium))
                    .foregroundStyle(AppTheme.brand)
                    .frame(width: 24)
                Text("Téléchargements")
                    .foregroundStyle(AppTheme.textPrimary)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppTheme.textTertiary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .dashboardCard(cornerRadius: 18, padding: 16)
    }

    private var siriCommandsLink: some View {
        NavigationLink {
            SiriCommandsView()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "mic.fill")
                    .font(.body.weight(.medium))
                    .foregroundStyle(AppTheme.brand)
                    .frame(width: 24)
                Text("Commandes Siri")
                    .foregroundStyle(AppTheme.textPrimary)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppTheme.textTertiary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .dashboardCard(cornerRadius: 18, padding: 16)
    }

    // MARK: Shared field styles

    private func settingsField(
        title: String,
        text: Binding<String>,
        placeholder: String,
        field: Field,
        keyboard: UIKeyboardType = .default
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.caption).foregroundStyle(AppTheme.textSecondary)
            TextField(placeholder, text: text)
                .foregroundStyle(AppTheme.textPrimary)
                .textFieldStyle(.plain)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(keyboard)
                .focused($focusedField, equals: field)
        }
    }

    private func settingsSecureField(title: String, text: Binding<String>, field: Field) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.caption).foregroundStyle(AppTheme.textSecondary)
            SecureField(title, text: text)
                .foregroundStyle(AppTheme.textPrimary)
                .textFieldStyle(.plain)
                .focused($focusedField, equals: field)
        }
    }

    private func settingsPillButton(_ title: String, tint: Color, fullWidth: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(.semibold))
                .frame(maxWidth: fullWidth ? .infinity : nil)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .foregroundStyle(.white)
                .background(Capsule().fill(tint))
        }
        .buttonStyle(.plain)
    }
}
