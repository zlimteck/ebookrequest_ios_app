import SwiftUI

struct BackupDestinationEditView: View {
    @Bindable var viewModel: BackupViewModel
    let destination: BackupDestination?
    @Environment(\.dismiss) private var dismiss

    @State private var type: BackupDestination.Kind
    @State private var label: String
    @State private var webdavUrl: String
    @State private var webdavUsername: String
    @State private var webdavPassword = ""
    @State private var s3Endpoint: String
    @State private var s3Bucket: String
    @State private var s3Region: String
    @State private var s3AccessKeyId: String
    @State private var s3Prefix: String
    @State private var s3SecretAccessKey = ""
    @State private var hasWebdavPassword: Bool
    @State private var hasS3SecretAccessKey: Bool
    @State private var isSaving = false
    @State private var isTesting = false
    @State private var testResult: Bool?

    init(viewModel: BackupViewModel, destination: BackupDestination?) {
        self.viewModel = viewModel
        self.destination = destination
        _type = State(initialValue: destination?.type ?? .webdav)
        _label = State(initialValue: destination?.label ?? "")
        _webdavUrl = State(initialValue: destination?.webdavUrl ?? "")
        _webdavUsername = State(initialValue: destination?.webdavUsername ?? "")
        _s3Endpoint = State(initialValue: destination?.s3Endpoint ?? "")
        _s3Bucket = State(initialValue: destination?.s3Bucket ?? "")
        _s3Region = State(initialValue: destination?.s3Region ?? "auto")
        _s3AccessKeyId = State(initialValue: destination?.s3AccessKeyId ?? "")
        _s3Prefix = State(initialValue: destination?.s3Prefix ?? "")
        _hasWebdavPassword = State(initialValue: destination?.hasWebdavPassword ?? false)
        _hasS3SecretAccessKey = State(initialValue: destination?.hasS3SecretAccessKey ?? false)
        // Same reasoning as `BackupViewModel.load()`: the destinations endpoint only sends
        // `_hasWebdavPassword`/`_hasS3SecretAccessKey`, never the masked value itself (unlike
        // Valentine/Prowlarr/Ultim-Zone, which echo back a literal "••••••••"). Synthesize the
        // same sentinel so the field visibly shows it's set instead of looking empty; the save/
        // test payload already treats it as "leave unchanged" (`webdavPasswordPayload`/
        // `s3SecretPayload` below only forward a real value, see their doc comments).
        _webdavPassword = State(initialValue: destination?.hasWebdavPassword == true ? "••••••••" : "")
        _s3SecretAccessKey = State(initialValue: destination?.hasS3SecretAccessKey == true ? "••••••••" : "")
    }

    var body: some View {
        ZStack {
            DashboardBackground()

            Form {
                Section {
                    Picker("Type", selection: $type) {
                        ForEach(BackupDestination.Kind.allCases) { kind in
                            Text(kind.displayName).tag(kind)
                        }
                    }
                    TextField("Nom (facultatif)", text: $label)
                        .textInputAutocapitalization(.sentences)
                }
                .listRowBackground(AppTheme.cardFill)

                if type == .webdav {
                    Section("WebDAV") {
                        TextField("URL", text: $webdavUrl)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .keyboardType(.URL)
                        TextField("Utilisateur", text: $webdavUsername)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        SecureField(hasWebdavPassword ? "Mot de passe enregistré" : "Mot de passe", text: $webdavPassword)
                    }
                    .listRowBackground(AppTheme.cardFill)
                } else {
                    Section("S3") {
                        TextField("Endpoint", text: $s3Endpoint)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .keyboardType(.URL)
                        TextField("Bucket", text: $s3Bucket)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        TextField("Région", text: $s3Region)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        TextField("Préfixe (facultatif)", text: $s3Prefix)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        TextField("Access Key ID", text: $s3AccessKeyId)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        SecureField(hasS3SecretAccessKey ? "Secret enregistré" : "Secret Access Key", text: $s3SecretAccessKey)
                    }
                    .listRowBackground(AppTheme.cardFill)
                }

                Section {
                    if let testResult {
                        Label(
                            testResult ? "Connexion réussie" : "Connexion impossible",
                            systemImage: testResult ? "checkmark.circle.fill" : "xmark.circle.fill"
                        )
                        .font(.caption)
                        .foregroundStyle(testResult ? AppTheme.statusGreen : AppTheme.statusRed)
                    }
                    Button("Tester la connexion") {
                        Task {
                            isTesting = true
                            testResult = await viewModel.testDestination(currentDestination(), webdavPassword: webdavPasswordPayload, s3SecretAccessKey: s3SecretPayload)
                            isTesting = false
                        }
                    }
                    .tint(AppTheme.brand)
                    .disabled(isTesting)
                    if isTesting {
                        ProgressView().tint(AppTheme.brand).frame(maxWidth: .infinity)
                    }
                    if let error = viewModel.destinationsErrorMessage {
                        Text(error).font(.caption).foregroundStyle(AppTheme.statusRed)
                    }
                }
                .listRowBackground(AppTheme.cardFill)

                if destination != nil {
                    Section {
                        Button("Supprimer cette destination", role: .destructive) {
                            Task {
                                await viewModel.deleteDestination(currentDestination())
                                dismiss()
                            }
                        }
                    }
                    .listRowBackground(AppTheme.cardFill)
                }
            }
            .scrollContentBackground(.hidden)
        }
        .navigationTitle(destination == nil ? "Nouvelle destination" : "Modifier la destination")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Annuler") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                if isSaving {
                    ProgressView().tint(AppTheme.brand)
                } else {
                    Button("Enregistrer") {
                        Task {
                            isSaving = true
                            let success = await viewModel.saveDestination(
                                currentDestination(), webdavPassword: webdavPasswordPayload, s3SecretAccessKey: s3SecretPayload,
                                isNew: destination == nil
                            )
                            isSaving = false
                            if success { dismiss() }
                        }
                    }
                }
            }
        }
    }

    private var webdavPasswordPayload: String? { webdavPassword.isEmpty ? nil : webdavPassword }
    private var s3SecretPayload: String? { s3SecretAccessKey.isEmpty ? nil : s3SecretAccessKey }

    private func currentDestination() -> BackupDestination {
        BackupDestination(
            id: destination?.id ?? "",
            type: type, label: label,
            webdavUrl: webdavUrl, webdavUsername: webdavUsername, hasWebdavPassword: hasWebdavPassword,
            s3Endpoint: s3Endpoint, s3Bucket: s3Bucket, s3Region: s3Region, s3AccessKeyId: s3AccessKeyId, s3Prefix: s3Prefix,
            hasS3SecretAccessKey: hasS3SecretAccessKey
        )
    }
}
