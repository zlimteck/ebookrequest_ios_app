import SwiftUI

/// Admin backup management: manual export, periodic schedule, remote destinations (S3/WebDAV),
/// and local history. Deliberately does **not** expose restoring a backup — that's an
/// irreversible, full-data-replacement operation (`POST /api/admin/backup/restore`), better done
/// from the web admin where the existing double-confirmation flow has room to breathe and there's
/// no risk of a stray tap on a phone. A note in the UI points admins there instead.
/// Which destination-edit sheet is on screen, if any — `.sheet(item:)` driven rather than
/// `.sheet(isPresented:)` + a separate `editingDestination` state var, because the latter can
/// present with a stale `nil` destination (the "add" sheet) on the very first tap of an existing
/// row: both `@State` writes happen in the same action, but `.sheet(isPresented:)`'s content
/// closure isn't guaranteed to see the second write before the first presentation animation
/// starts. `.sheet(item:)` ties presentation directly to the value itself, so there's no window
/// where the sheet can render before `editingDestination` catches up.
private enum BackupDestinationSheetItem: Identifiable {
    case new
    case edit(BackupDestination)

    var id: String {
        switch self {
        case .new: return "new"
        case .edit(let destination): return destination.id
        }
    }

    var destination: BackupDestination? {
        if case .edit(let destination) = self { return destination }
        return nil
    }
}

struct BackupView: View {
    @Environment(SessionManager.self) private var session
    @State private var viewModel: BackupViewModel?
    @State private var exportPassword = ""
    @State private var destinationSheetItem: BackupDestinationSheetItem?

    var body: some View {
        ZStack {
            DashboardBackground()

            if let viewModel {
                content(viewModel)
            } else {
                ProgressView().tint(AppTheme.brand)
            }
        }
        .navigationTitle("Sauvegarde")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if viewModel == nil {
                viewModel = BackupViewModel(client: session.apiClient)
            }
            await viewModel?.load()
        }
        .sheet(item: $destinationSheetItem) { item in
            if let viewModel {
                NavigationStack {
                    BackupDestinationEditView(viewModel: viewModel, destination: item.destination)
                }
            }
        }
    }

    @ViewBuilder
    private func content(_ viewModel: BackupViewModel) -> some View {
        @Bindable var viewModel = viewModel

        Form {
            Section {
                Text("Pour restaurer une sauvegarde, utilisez l'interface d'administration web. C'est une opération irréversible qui remplace toutes les données du serveur, volontairement réservée au web pour éviter un geste accidentel depuis le téléphone.")
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
            }
            .listRowBackground(AppTheme.cardFill)

            Section {
                SecureField("Mot de passe (facultatif)", text: $exportPassword)
                Button {
                    Task { await viewModel.exportBackup(password: exportPassword) }
                } label: {
                    if viewModel.isExporting {
                        ProgressView().tint(AppTheme.brand).frame(maxWidth: .infinity)
                    } else {
                        Text("Exporter maintenant").frame(maxWidth: .infinity)
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(AppTheme.brand)
                .disabled(viewModel.isExporting)
                if let error = viewModel.exportErrorMessage {
                    Text(error).font(.caption).foregroundStyle(AppTheme.statusRed)
                }
            } header: {
                Text("Export manuel")
            } footer: {
                Text("Génère une archive de toutes les données du serveur, à conserver ailleurs.")
            }
            .listRowBackground(AppTheme.cardFill)

            Section {
                Toggle("Sauvegarde automatique", isOn: $viewModel.autoEnabled)
                    .tint(AppTheme.brand)
                LabeledContent("Intervalle (heures)") {
                    TextField("24", text: $viewModel.cronIntervalText)
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.trailing)
                }
                .foregroundStyle(AppTheme.textPrimary)
                LabeledContent("Rétention (nombre)") {
                    TextField("7", text: $viewModel.retentionCountText)
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.trailing)
                }
                .foregroundStyle(AppTheme.textPrimary)
                SecureField(viewModel.hasEncryptionPassword ? "Mot de passe de chiffrement enregistré" : "Mot de passe de chiffrement (facultatif)", text: $viewModel.encryptionPassword)
                if let lastRestoreAt = viewModel.lastRestoreAt {
                    LabeledContent("Dernière restauration", value: lastRestoreAt.formatted(date: .abbreviated, time: .shortened))
                        .foregroundStyle(AppTheme.textPrimary)
                }

                HStack {
                    Button("Lancer maintenant") {
                        Task { await viewModel.runAutoBackupNow() }
                    }
                    .tint(AppTheme.brand)
                    .disabled(viewModel.isRunningNow)

                    Spacer()

                    Button("Enregistrer") {
                        Task { await viewModel.saveConfig() }
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(AppTheme.brand)
                    .disabled(viewModel.isSavingConfig)
                }
                if viewModel.isRunningNow || viewModel.isSavingConfig {
                    ProgressView().tint(AppTheme.brand).frame(maxWidth: .infinity)
                }
                if let error = viewModel.configErrorMessage {
                    Text(error).font(.caption).foregroundStyle(AppTheme.statusRed)
                }
            } header: {
                Text("Planification")
            }
            .listRowBackground(AppTheme.cardFill)

            Section {
                ForEach(viewModel.destinations) { destination in
                    Button {
                        destinationSheetItem = .edit(destination)
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(destination.label.isEmpty ? destination.type.displayName : destination.label)
                                    .foregroundStyle(AppTheme.textPrimary)
                                Text(destination.type.displayName)
                                    .font(.caption)
                                    .foregroundStyle(AppTheme.textSecondary)
                            }
                            Spacer()
                            destinationHealthBadge(viewModel, destinationId: destination.id)
                        }
                    }
                }
                .onDelete { offsets in
                    for index in offsets {
                        let destination = viewModel.destinations[index]
                        Task { await viewModel.deleteDestination(destination) }
                    }
                }
                Button("Ajouter une destination") {
                    destinationSheetItem = .new
                }
                .tint(AppTheme.brand)
                if let error = viewModel.destinationsErrorMessage {
                    Text(error).font(.caption).foregroundStyle(AppTheme.statusRed)
                }
            } header: {
                Text("Destinations distantes")
            } footer: {
                Text("Copie chaque sauvegarde automatique vers un stockage S3 ou WebDAV, en plus du dossier local du serveur.")
            }
            .listRowBackground(AppTheme.cardFill)

            Section {
                if viewModel.history.isEmpty && !viewModel.isLoadingHistory {
                    Text("Aucune sauvegarde pour l'instant.")
                        .foregroundStyle(AppTheme.textSecondary)
                }
                ForEach(viewModel.history) { entry in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 4) {
                                Text(entry.filename).lineLimit(1).truncationMode(.middle)
                                if entry.isEncrypted {
                                    Image(systemName: "lock.fill").font(.caption2).foregroundStyle(AppTheme.textTertiary)
                                }
                            }
                            .foregroundStyle(AppTheme.textPrimary)
                            Text("\(ByteCountFormatter.string(fromByteCount: Int64(entry.size), countStyle: .file)) · \(entry.createdAt.formatted(date: .abbreviated, time: .shortened))")
                                .font(.caption)
                                .foregroundStyle(AppTheme.textSecondary)
                        }
                        Spacer()
                        Button {
                            Task { await viewModel.downloadHistoryFile(entry) }
                        } label: {
                            Image(systemName: "square.and.arrow.down")
                        }
                        .buttonStyle(.plain)
                        .tint(AppTheme.brand)
                    }
                }
                .onDelete { offsets in
                    for index in offsets {
                        let entry = viewModel.history[index]
                        Task { await viewModel.deleteHistoryFile(entry) }
                    }
                }
                if let error = viewModel.historyErrorMessage {
                    Text(error).font(.caption).foregroundStyle(AppTheme.statusRed)
                }
            } header: {
                Text("Historique")
            }
            .listRowBackground(AppTheme.cardFill)
        }
        .scrollContentBackground(.hidden)
        .refreshable { await viewModel.load() }
        .sheet(item: Binding(
            get: { viewModel.exportedFileURL.map(ShareableFile.init) },
            set: { if $0 == nil { viewModel.exportedFileURL = nil } }
        )) { file in
            ActivityShareSheet(items: [file.url])
        }
        .sheet(item: Binding(
            get: { viewModel.downloadedFileURL.map(ShareableFile.init) },
            set: { if $0 == nil { viewModel.downloadedFileURL = nil } }
        )) { file in
            ActivityShareSheet(items: [file.url])
        }
    }

    /// Optimistic by design: assume connected until a real check says otherwise, same reasoning
    /// as `BookStorageView`'s own status badge (see its doc comment).
    private func destinationHealthBadge(_ viewModel: BackupViewModel, destinationId: String) -> some View {
        let isConnected = viewModel.destinationHealth[destinationId]?.connected ?? true
        return Image(systemName: isConnected ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
            .foregroundStyle(isConnected ? AppTheme.statusGreen : AppTheme.statusRed)
            .font(.caption)
    }
}
