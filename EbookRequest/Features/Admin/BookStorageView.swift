import SwiftUI

/// Admin ebook storage configuration: local/WebDAV/S3 mode, connection test, and migration with
/// progress tracking. Server-side feature marked beta (see `BookStorageService`'s doc comment),
/// same "BÊTA" badge treatment as Prowlarr's — a fresh integration without much real-world
/// coverage yet across different WebDAV/S3 setups.
struct BookStorageView: View {
    @Environment(SessionManager.self) private var session
    @State private var viewModel: BookStorageViewModel?
    @State private var isPresentingMigrateConfirmation = false

    var body: some View {
        ZStack {
            DashboardBackground()

            if let viewModel {
                content(viewModel)
            } else {
                ProgressView().tint(AppTheme.brand)
            }
        }
        .navigationTitle("Stockage des ebooks")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if viewModel == nil {
                viewModel = BookStorageViewModel(client: session.apiClient)
            }
            await viewModel?.load()
        }
        .onDisappear {
            viewModel?.stopPolling()
        }
    }

    @ViewBuilder
    private func content(_ viewModel: BookStorageViewModel) -> some View {
        @Bindable var viewModel = viewModel

        Form {
            Section {
                Picker("Mode", selection: $viewModel.mode) {
                    ForEach(BookStorageConfig.Mode.allCases) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }
                if let stats = viewModel.stats {
                    LabeledContent("Fichiers", value: "\(stats.fileCount)")
                        .foregroundStyle(AppTheme.textPrimary)
                    LabeledContent("Taille totale", value: ByteCountFormatter.string(fromByteCount: Int64(stats.totalBytes), countStyle: .file))
                        .foregroundStyle(AppTheme.textPrimary)
                }
                if viewModel.mode != .local {
                    // Optimistic by design: assume connected until a real check says otherwise,
                    // rather than a neutral "unverified" state that would flash on every visit
                    // while `load()`'s fresh check is still in flight (seeded from the last
                    // known result when available, see `BookStorageViewModel.init`).
                    let health = viewModel.connectionHealth
                    let isConnected = health.map { $0.mode != viewModel.mode.rawValue || $0.connected != false } ?? true
                    Label(
                        isConnected ? "Connecté" : "Déconnecté",
                        systemImage: isConnected ? "checkmark.circle.fill" : "exclamationmark.triangle.fill"
                    )
                    .font(.caption)
                    .foregroundStyle(isConnected ? AppTheme.statusGreen : AppTheme.statusRed)
                    if let error = health?.error, health?.mode == viewModel.mode.rawValue {
                        Text(error).font(.caption).foregroundStyle(AppTheme.statusRed)
                    }
                }
            } header: {
                HStack(spacing: 6) {
                    Text("Mode de stockage")
                    betaBadge
                }
            } footer: {
                Text("Où les fichiers ebook téléchargés sont physiquement stockés sur le serveur. Changer de mode ne déplace aucun fichier automatiquement, utilisez la migration ci-dessous.")
            }
            .listRowBackground(AppTheme.cardFill)

            if viewModel.mode == .webdav {
                Section("WebDAV") {
                    TextField("URL", text: $viewModel.webdavUrl)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                    TextField("Utilisateur", text: $viewModel.webdavUsername)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    SecureField(viewModel.hasWebdavPassword ? "Mot de passe enregistré" : "Mot de passe", text: $viewModel.webdavPassword)
                }
                .listRowBackground(AppTheme.cardFill)
            } else if viewModel.mode == .s3 {
                Section("S3") {
                    TextField("Endpoint", text: $viewModel.s3Endpoint)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                    TextField("Bucket", text: $viewModel.s3Bucket)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField("Région", text: $viewModel.s3Region)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField("Préfixe (facultatif)", text: $viewModel.s3Prefix)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField("Access Key ID", text: $viewModel.s3AccessKeyId)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    SecureField(viewModel.hasS3SecretAccessKey ? "Secret enregistré" : "Secret Access Key", text: $viewModel.s3SecretAccessKey)
                }
                .listRowBackground(AppTheme.cardFill)
            }

            if viewModel.mode != .local {
                Section {
                    if let testResult = viewModel.testResult {
                        Label(
                            testResult ? "Connexion réussie" : "Connexion impossible",
                            systemImage: testResult ? "checkmark.circle.fill" : "xmark.circle.fill"
                        )
                        .font(.caption)
                        .foregroundStyle(testResult ? AppTheme.statusGreen : AppTheme.statusRed)
                    }
                    HStack {
                        Button("Tester la connexion") {
                            Task { await viewModel.testConnection() }
                        }
                        .tint(AppTheme.brand)
                        .disabled(viewModel.isTesting)

                        Spacer()

                        Button("Enregistrer") {
                            Task { await viewModel.save() }
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(AppTheme.brand)
                        .disabled(viewModel.isSaving)
                    }
                    if viewModel.isTesting || viewModel.isSaving {
                        ProgressView().tint(AppTheme.brand).frame(maxWidth: .infinity)
                    }
                    if let error = viewModel.errorMessage {
                        Text(error).font(.caption).foregroundStyle(AppTheme.statusRed)
                    }
                }
                .listRowBackground(AppTheme.cardFill)
            } else if viewModel.errorMessage != nil || viewModel.isSaving {
                Section {
                    Button("Enregistrer") {
                        Task { await viewModel.save() }
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(AppTheme.brand)
                    .disabled(viewModel.isSaving)
                    if let error = viewModel.errorMessage {
                        Text(error).font(.caption).foregroundStyle(AppTheme.statusRed)
                    }
                }
                .listRowBackground(AppTheme.cardFill)
            }

            Section {
                if let status = viewModel.migrationStatus, status.running {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(status.direction == .toLocal ? "Migration distant → local en cours…" : "Migration local → distant en cours…")
                            .foregroundStyle(AppTheme.textPrimary)
                        ProgressView(value: status.total > 0 ? Double(status.copied + status.failed) : 0, total: Double(max(status.total, 1)))
                            .tint(AppTheme.brand)
                        Text("\(status.copied) copié(s), \(status.failed) échec(s)\(status.total > 0 ? " sur \(status.total)" : "")")
                            .font(.caption)
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                } else {
                    if let status = viewModel.migrationStatus, status.copied > 0 || status.failed > 0 {
                        Text("Dernière migration : \(status.copied) copié(s), \(status.failed) échec(s).")
                            .font(.caption)
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                    Button("Migrer local → distant") {
                        isPresentingMigrateConfirmation = true
                    }
                    .tint(AppTheme.brand)
                    .disabled(viewModel.mode == .local)
                    .confirmationDialog(
                        "Migrer tous les fichiers vers \(viewModel.mode.displayName) ?",
                        isPresented: $isPresentingMigrateConfirmation,
                        titleVisibility: .visible
                    ) {
                        Button("Migrer") {
                            Task { await viewModel.startMigrationToRemote() }
                        }
                        Button("Annuler", role: .cancel) {}
                    } message: {
                        Text("Copie tous les fichiers locaux vers la destination configurée. Peut prendre du temps et consommer de la bande passante selon le volume. L'original local n'est pas supprimé.")
                    }
                    Button("Migrer distant → local") {
                        Task { await viewModel.startMigrationToLocal() }
                    }
                    .tint(AppTheme.brand)
                }
                if let error = viewModel.migrationErrorMessage {
                    Text(error).font(.caption).foregroundStyle(AppTheme.statusRed)
                }
            } header: {
                Text("Migration")
            } footer: {
                Text("Copie les fichiers existants vers la destination choisie, sans supprimer l'original. Peut prendre du temps selon le nombre de fichiers.")
            }
            .listRowBackground(AppTheme.cardFill)
        }
        .scrollContentBackground(.hidden)
        .refreshable { await viewModel.load() }
    }

    private var betaBadge: some View {
        Text("BÊTA")
            .font(.caption2.weight(.bold))
            .foregroundStyle(AppTheme.brand)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(AppTheme.brand.opacity(0.15), in: .capsule)
    }
}
