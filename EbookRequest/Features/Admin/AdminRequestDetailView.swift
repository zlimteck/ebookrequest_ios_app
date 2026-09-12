import SwiftUI
import UniformTypeIdentifiers

struct AdminRequestDetailView: View {
    @State private var viewModel: AdminRequestDetailViewModel
    @State private var isPresentingFileImporter = false
    @State private var showCancelReasonPrompt = false
    @State private var cancelReason = ""
    @State private var isPresentingMetadataPicker = false

    init(request: BookRequest, client: APIClient) {
        _viewModel = State(initialValue: AdminRequestDetailViewModel(request: request, client: client))
    }

    private var request: BookRequest { viewModel.request }

    var body: some View {
        ZStack {
            DashboardBackground()

            Form {
                Section {
                    HStack(alignment: .top, spacing: 16) {
                        AsyncImage(url: request.thumbnail.secureImageURL) { phase in
                            if let image = phase.image {
                                image.resizable().aspectRatio(contentMode: .fill)
                            } else {
                                Image(systemName: "book.closed.fill").foregroundStyle(AppTheme.textTertiary)
                                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                            }
                        }
                        .frame(width: 70, height: 96)
                        .background(AppTheme.imagePlaceholderFill, in: .rect(cornerRadius: 8))
                        .clipShape(.rect(cornerRadius: 8))

                        VStack(alignment: .leading, spacing: 6) {
                            Text(request.title).font(.headline).foregroundStyle(AppTheme.textPrimary)
                            Text(request.author).foregroundStyle(AppTheme.textSecondary)
                            Text("Demandé par \(request.username)").font(.caption).foregroundStyle(AppTheme.textTertiary)
                            RequestStatusPill(status: request.status)
                        }
                    }
                }
                .listRowBackground(AppTheme.cardFill)

                if request.thumbnail.isEmpty {
                    Section {
                        metadataSuggestionContent
                    }
                    .listRowBackground(AppTheme.cardFill)
                }

                Section("Statut") {
                    ForEach(RequestStatus.allCases) { status in
                        Button {
                            if status == .canceled {
                                showCancelReasonPrompt = true
                            } else {
                                Task { await viewModel.updateStatus(status) }
                            }
                        } label: {
                            HStack {
                                Text(status.displayName).foregroundStyle(AppTheme.textPrimary)
                                Spacer()
                                if request.status == status {
                                    Image(systemName: "checkmark").foregroundStyle(AppTheme.brand)
                                }
                            }
                        }
                        .disabled(viewModel.isUpdatingStatus)
                    }
                }
                .listRowBackground(AppTheme.cardFill)

                Section("Lien de téléchargement") {
                    if !request.downloadLink.isEmpty {
                        Text(request.downloadLink).font(.caption).foregroundStyle(AppTheme.textSecondary).lineLimit(2)
                    } else if !request.filePath.isEmpty {
                        Label("Fichier hébergé sur le serveur", systemImage: "internaldrive")
                            .font(.caption)
                            .foregroundStyle(AppTheme.textSecondary)
                    }

                    TextField("Lien externe (https://...)", text: $viewModel.downloadLinkDraft)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                    Button("Enregistrer le lien") {
                        Task { await viewModel.saveDownloadLink() }
                    }
                    .tint(AppTheme.brand)
                    .disabled(viewModel.downloadLinkDraft.trimmingCharacters(in: .whitespaces).isEmpty || viewModel.isSavingLink)

                    Button {
                        isPresentingFileImporter = true
                    } label: {
                        if viewModel.isUploadingFile {
                            ProgressView().tint(.white)
                        } else {
                            Label("Téléverser un fichier", systemImage: "square.and.arrow.up")
                        }
                    }
                    .tint(AppTheme.brand)
                    .disabled(viewModel.isUploadingFile)
                }
                .listRowBackground(AppTheme.cardFill)

                Section("Commentaire admin (visible par l'utilisateur)") {
                    TextField("Commentaire", text: $viewModel.adminComment, axis: .vertical)
                        .lineLimit(3...6)
                    Button("Enregistrer le commentaire") {
                        Task { await viewModel.saveComment() }
                    }
                    .tint(AppTheme.brand)
                    .disabled(viewModel.isSavingComment)
                }
                .listRowBackground(AppTheme.cardFill)

                if let errorMessage = viewModel.errorMessage {
                    Section {
                        Text(errorMessage).foregroundStyle(AppTheme.statusRed)
                    }
                    .listRowBackground(AppTheme.cardFill)
                }
            }
            .scrollContentBackground(.hidden)
        }
        .navigationTitle(request.title)
        .navigationBarTitleDisplayMode(.inline)
        .alert("Raison de l'annulation", isPresented: $showCancelReasonPrompt) {
            TextField("Raison (optionnel)", text: $cancelReason)
            Button("Annuler la demande", role: .destructive) {
                Task {
                    await viewModel.updateStatus(.canceled, reason: cancelReason.isEmpty ? nil : cancelReason)
                    cancelReason = ""
                }
            }
            Button("Fermer", role: .cancel) {}
        }
        .fileImporter(isPresented: $isPresentingFileImporter, allowedContentTypes: [.data], allowsMultipleSelection: false) { result in
            guard case .success(let urls) = result, let url = urls.first else { return }
            handlePickedFile(url)
        }
        .sheet(isPresented: $isPresentingMetadataPicker) {
            NavigationStack {
                metadataPickerSheet
            }
        }
        .task {
            // Search runs automatically; applying a result always needs an explicit tap —
            // see `RequestDetailView` for why (avoids silently applying a wrong match on an
            // ambiguous title, the exact failure mode the server's candidates-preview flow
            // was built to prevent).
            if request.thumbnail.isEmpty {
                await viewModel.loadMetadataCandidates()
            }
        }
    }

    private func handlePickedFile(_ url: URL) {
        guard url.startAccessingSecurityScopedResource() else { return }
        defer { url.stopAccessingSecurityScopedResource() }
        guard let data = try? Data(contentsOf: url) else { return }
        let mimeType = UTType(filenameExtension: url.pathExtension)?.preferredMIMEType ?? "application/octet-stream"
        Task { await viewModel.uploadFile(filename: url.lastPathComponent, mimeType: mimeType, data: data) }
    }

    // MARK: Metadata recovery

    @ViewBuilder
    private var metadataSuggestionContent: some View {
        Label("Couverture manquante", systemImage: "sparkle.magnifyingglass")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(AppTheme.brand)

        if viewModel.isLoadingMetadataCandidates {
            HStack {
                ProgressView().tint(AppTheme.brand)
                Text("Recherche sur Google Books…").font(.caption).foregroundStyle(AppTheme.textSecondary)
            }
        } else if let topCandidate = viewModel.metadataCandidates.first {
            HStack(spacing: 12) {
                AsyncImage(url: topCandidate.thumbnail?.secureImageURL) { phase in
                    if let image = phase.image {
                        image.resizable().aspectRatio(contentMode: .fill)
                    } else {
                        Image(systemName: "book.closed").foregroundStyle(AppTheme.textTertiary)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
                .frame(width: 40, height: 56)
                .background(AppTheme.imagePlaceholderFill, in: .rect(cornerRadius: 6))
                .clipShape(.rect(cornerRadius: 6))

                VStack(alignment: .leading, spacing: 2) {
                    Text(topCandidate.title).font(.subheadline.weight(.medium)).foregroundStyle(AppTheme.textPrimary).lineLimit(2)
                    Text(topCandidate.authors).font(.caption).foregroundStyle(AppTheme.textSecondary)
                }
            }

            HStack(spacing: 10) {
                Button("Utiliser cette couverture") {
                    Task { await viewModel.applyMetadataCandidate(topCandidate) }
                }
                .buttonStyle(.borderedProminent)
                .tint(AppTheme.brand)
                .disabled(viewModel.isApplyingMetadataCandidate)

                Button("Voir d'autres résultats") {
                    isPresentingMetadataPicker = true
                }
                .tint(AppTheme.brand)
            }
        } else {
            Text(viewModel.metadataErrorMessage ?? "Aucune correspondance trouvée automatiquement.")
                .font(.caption)
                .foregroundStyle(AppTheme.textSecondary)
            Button("Rechercher manuellement") {
                isPresentingMetadataPicker = true
            }
            .tint(AppTheme.brand)
        }
    }

    @ViewBuilder
    private var metadataPickerSheet: some View {
        ZStack {
            DashboardBackground()

            Group {
                if viewModel.isLoadingMetadataCandidates {
                    ProgressView().tint(AppTheme.brand)
                } else if let error = viewModel.metadataErrorMessage, viewModel.metadataCandidates.isEmpty {
                    ContentUnavailableView(error, systemImage: "exclamationmark.triangle")
                } else {
                    List {
                        if let error = viewModel.metadataErrorMessage {
                            Text(error).foregroundStyle(AppTheme.statusRed)
                                .listRowBackground(Color.clear)
                        }
                        ForEach(viewModel.metadataCandidates) { candidate in
                            metadataCandidateRow(candidate)
                        }
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                }
            }
        }
        .navigationTitle("Choisir le bon livre")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Fermer") { isPresentingMetadataPicker = false }
            }
        }
        .overlay {
            if viewModel.isApplyingMetadataCandidate {
                ZStack {
                    Color.black.opacity(0.3).ignoresSafeArea()
                    ProgressView().tint(AppTheme.brand)
                }
            }
        }
    }

    private func metadataCandidateRow(_ candidate: MetadataCandidate) -> some View {
        Button {
            Task {
                if await viewModel.applyMetadataCandidate(candidate) {
                    isPresentingMetadataPicker = false
                }
            }
        } label: {
            HStack(spacing: 12) {
                AsyncImage(url: candidate.thumbnail?.secureImageURL) { phase in
                    if let image = phase.image {
                        image.resizable().aspectRatio(contentMode: .fill)
                    } else {
                        Image(systemName: "book.closed").foregroundStyle(AppTheme.textTertiary)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
                .frame(width: 44, height: 60)
                .background(AppTheme.imagePlaceholderFill, in: .rect(cornerRadius: 6))
                .clipShape(.rect(cornerRadius: 6))

                VStack(alignment: .leading, spacing: 2) {
                    Text(candidate.title).font(.body.weight(.medium)).foregroundStyle(AppTheme.textPrimary).lineLimit(2)
                    Text(candidate.authors).font(.subheadline).foregroundStyle(AppTheme.textSecondary)
                }
            }
        }
        .buttonStyle(.plain)
        .dashboardCard(cornerRadius: 14, padding: 10)
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
    }
}
