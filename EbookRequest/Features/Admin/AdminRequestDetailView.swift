import SwiftUI
import UniformTypeIdentifiers

struct AdminRequestDetailView: View {
    @State private var viewModel: AdminRequestDetailViewModel
    @State private var isPresentingFileImporter = false
    @State private var isPresentingExistingFilePicker = false
    @State private var showCancelReasonPrompt = false
    @State private var cancelReason = ""
    @State private var isPresentingMetadataPicker = false
    @State private var isPresentingConnectorsSearch = false
    @State private var isPresentingDiscussion = false
    @State private var isPresentingEdit = false
    private let client: APIClient

    init(request: BookRequest, client: APIClient) {
        _viewModel = State(initialValue: AdminRequestDetailViewModel(request: request, client: client))
        self.client = client
    }

    private var request: BookRequest { viewModel.request }

    /// Just the filename, not the full `books/…` relative path — that prefix is an
    /// implementation detail, not something worth showing an admin.
    private var currentFileName: String {
        request.filePath.split(separator: "/").last.map(String.init) ?? request.filePath
    }

    /// Non-interactive summary row of the current state (link vs. local file vs. nothing yet) —
    /// used to read as a plain informational row, same icon-circle + title/subtitle shape as a
    /// list-entry row elsewhere in the app, rather than a blue `Label` that looked tappable but
    /// wasn't.
    @ViewBuilder
    private var currentDownloadLinkState: some View {
        HStack(spacing: 12) {
            Image(systemName: request.downloadLink.isEmpty && request.filePath.isEmpty ? "questionmark.circle" : (request.downloadLink.isEmpty ? "internaldrive.fill" : "link"))
                .font(.title3)
                .foregroundStyle(request.downloadLink.isEmpty && request.filePath.isEmpty ? AppTheme.textTertiary : AppTheme.brand)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                if !request.downloadLink.isEmpty {
                    Text("Lien externe").foregroundStyle(AppTheme.textPrimary)
                    Text(request.downloadLink).font(.caption).foregroundStyle(AppTheme.textSecondary).lineLimit(1)
                } else if !request.filePath.isEmpty {
                    Text("Fichier sur le serveur").foregroundStyle(AppTheme.textPrimary)
                    Text(currentFileName).font(.caption).foregroundStyle(AppTheme.textSecondary).lineLimit(1)
                } else {
                    Text("Aucun fichier ni lien pour le moment").foregroundStyle(AppTheme.textTertiary)
                }
            }
        }
        .padding(.vertical, 2)
    }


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

                // No `hasOwnValentineAccount` gating here unlike the user-facing
                // `RequestDetailView` — an admin may legitimately want to check any request's
                // Valentine page regardless of whose account (shared or personal) fulfilled it.
                let infoLinks = InfoLinksRow.items(for: request, showsSourceLink: true)
                if !infoLinks.isEmpty {
                    Section("Liens") {
                        InfoLinksRow(items: infoLinks)
                    }
                    .listRowBackground(AppTheme.cardFill)
                }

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

                // A single `Section` (one card), each sub-group being ONE row (a `VStack` of
                // its own caption + control) rather than its own `Section`/`Divider()` — either
                // of those breaks a `Form` up into multiple visually separate cards, or (a bare
                // `Divider()`) becomes its own blank-looking row. This is the same trick
                // `settingsField`/the "Mot de passe" field already use elsewhere: a caption
                // stacked directly above its control, together forming a single row.
                Section("Lien de téléchargement") {
                    currentDownloadLinkState
                        .listRowSeparator(.hidden)

                    VStack(alignment: .leading, spacing: 8) {
                        TextField("Lien externe (https://...)", text: $viewModel.downloadLinkDraft)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .keyboardType(.URL)
                        Button {
                            Task { await viewModel.saveDownloadLink() }
                        } label: {
                            Label("Enregistrer le lien", systemImage: "link.badge.plus")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .tint(AppTheme.brand)
                        .disabled(viewModel.downloadLinkDraft.trimmingCharacters(in: .whitespaces).isEmpty || viewModel.isSavingLink)
                    }
                    .padding(.vertical, 2)
                    .listRowSeparator(.hidden)

                    HStack(spacing: 10) {
                        Button {
                            isPresentingFileImporter = true
                        } label: {
                            Group {
                                if viewModel.isUploadingFile {
                                    if let progress = viewModel.uploadProgress {
                                        Text("\(Int(progress * 100)) %")
                                    } else {
                                        ProgressView().tint(AppTheme.brand)
                                    }
                                } else {
                                    Label("Téléverser", systemImage: "square.and.arrow.up")
                                }
                            }
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .tint(AppTheme.brand)
                        .disabled(viewModel.isUploadingFile)

                        Button {
                            isPresentingExistingFilePicker = true
                            Task { await viewModel.loadExistingFilesIfNeeded() }
                        } label: {
                            Group {
                                if viewModel.isSelectingExistingFile {
                                    ProgressView().tint(AppTheme.brand)
                                } else {
                                    Label("Fichiers", systemImage: "internaldrive")
                                }
                            }
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .tint(AppTheme.brand)
                        .disabled(viewModel.isSelectingExistingFile)
                    }
                    .padding(.vertical, 2)
                    .listRowSeparator(.hidden)

                    Button {
                        isPresentingConnectorsSearch = true
                    } label: {
                        Label("Rechercher sur les connecteurs", systemImage: "magnifyingglass")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .tint(AppTheme.brand)
                    .listRowSeparator(.hidden)

                    if let successMessage = viewModel.successMessage {
                        Label(successMessage, systemImage: "checkmark.circle.fill").foregroundStyle(AppTheme.statusGreen)
                    }
                    if let errorMessage = viewModel.errorMessage {
                        Text(errorMessage).foregroundStyle(AppTheme.statusRed)
                    }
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
            }
            .scrollContentBackground(.hidden)
        }
        .navigationTitle(request.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            // Admin can edit any request regardless of status — the server's `editUserRequest`
            // bypasses the pending/completed-only restriction it applies to a regular user for
            // an admin caller (see `BookRequest.isEditableByUser`'s doc comment for the user-side
            // equivalent, which stays status-gated).
            ToolbarItem(placement: .primaryAction) {
                Button {
                    isPresentingEdit = true
                } label: {
                    Label("Modifier", systemImage: "pencil")
                }
            }
            ToolbarItem(placement: .primaryAction) {
                Button {
                    isPresentingDiscussion = true
                } label: {
                    DiscussionToolbarIcon(unseenCount: request.unseenByAdminCommentsCount)
                }
                .tint(AppTheme.brand)
            }
        }
        .sheet(isPresented: $isPresentingEdit) {
            NavigationStack {
                EditRequestView(request: request) { _ in
                    Task { await viewModel.refresh() }
                }
            }
        }
        .navigationDestination(isPresented: $isPresentingDiscussion) {
            MessageThreadView(
                comments: request.comments,
                draft: Binding(get: { viewModel.commentDraft }, set: { viewModel.commentDraft = $0 }),
                isSending: viewModel.isSendingComment,
                errorMessage: viewModel.errorMessage,
                isMine: { $0.role == .admin },
                onSend: { Task { await viewModel.sendComment() } }
            )
        }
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
        .sheet(isPresented: $isPresentingExistingFilePicker) {
            NavigationStack {
                existingFilePickerSheet
            }
        }
        .sheet(isPresented: $isPresentingConnectorsSearch) {
            NavigationStack {
                ConnectorsSearchView(requestId: request.id, initialQuery: request.title, client: client) {
                    Task { await viewModel.refresh() }
                }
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
            await viewModel.markCommentsSeen()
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

    // MARK: Existing file picker

    @State private var existingFileSearch = ""

    private static let fileSizeFormatter: ByteCountFormatter = {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        return formatter
    }()

    private var filteredExistingFiles: [AdminUploadedFile] {
        guard !existingFileSearch.isEmpty else { return viewModel.existingFiles }
        return viewModel.existingFiles.filter { $0.name.localizedCaseInsensitiveContains(existingFileSearch) }
    }

    @ViewBuilder
    private var existingFilePickerSheet: some View {
        ZStack {
            DashboardBackground()

            Group {
                if viewModel.isLoadingExistingFiles {
                    ProgressView().tint(AppTheme.brand)
                } else if let error = viewModel.existingFilesErrorMessage, viewModel.existingFiles.isEmpty {
                    ContentUnavailableView(error, systemImage: "exclamationmark.triangle")
                } else if viewModel.existingFiles.isEmpty {
                    ContentUnavailableView(
                        "Aucun fichier",
                        systemImage: "folder",
                        description: Text("Aucun fichier n'a encore été téléversé sur le serveur.")
                    )
                } else {
                    List {
                        ForEach(filteredExistingFiles) { file in
                            existingFileRow(file)
                        }
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                    .searchable(text: $existingFileSearch, placement: .navigationBarDrawer(displayMode: .always), prompt: "Nom du fichier")
                }
            }
        }
        .navigationTitle("Fichier existant")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Fermer") { isPresentingExistingFilePicker = false }
            }
        }
        .overlay {
            if viewModel.isSelectingExistingFile {
                ZStack {
                    Color.black.opacity(0.3).ignoresSafeArea()
                    ProgressView().tint(AppTheme.brand)
                }
            }
        }
    }

    private func existingFileRow(_ file: AdminUploadedFile) -> some View {
        Button {
            Task {
                await viewModel.selectExistingFile(file)
                isPresentingExistingFilePicker = false
            }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "doc.fill")
                    .font(.title3)
                    .foregroundStyle(AppTheme.brand)
                    .frame(width: 28)

                VStack(alignment: .leading, spacing: 2) {
                    Text(file.name)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(AppTheme.textPrimary)
                        .lineLimit(1)
                    Text("\(Self.fileSizeFormatter.string(fromByteCount: Int64(file.size))) · \(file.modifiedAt.formatted(date: .abbreviated, time: .shortened))")
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                }

                Spacer()
            }
        }
        .buttonStyle(.plain)
        .dashboardCard(cornerRadius: 14, padding: 10)
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
    }
}
