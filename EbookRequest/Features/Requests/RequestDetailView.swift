import SwiftUI

struct RequestDetailView: View {
    @State private var viewModel: RequestDetailViewModel
    @State private var showDeleteConfirmation = false
    @State private var isPresentingEdit = false
    @State private var isPresentingMetadataPicker = false
    @State private var isPresentingFixShelves = false
    @State private var isPresentingSendByEmail = false
    @State private var isPresentingDiscussion = false
    /// The `ReadingEntry` auto-created for this request once completed, if any — fetched once up
    /// front (see the `.task` below) so the reader can resume at its `epubLocation` instead of
    /// always restarting from the beginning. Re-looked-up on close for the commit, since by then
    /// it may have just been created (a request completing *during* this screen's lifetime).
    @State private var linkedReadingEntry: ReadingEntry?
    /// Gates the Valentine "Voir sur…" button — only shown for a request whose connector is
    /// Valentine if this user has their *own* configured account (same restriction as the web's
    /// `getUserInfoLink`: a request fulfilled through the shared admin account isn't this user's
    /// to browse on Valentine's own site). Fourtoutici has no such account/gating.
    @State private var hasOwnValentineAccount = false
    @Environment(\.dismiss) private var dismiss
    @Environment(SessionManager.self) private var session
    private let client: APIClient
    /// Set only when this screen was reached by continuing a reading-`Handoff` activity
    /// (`RequestListView`'s `.continueReadingHandoff` listener) — tells `BookDownloadButton` to
    /// jump straight into the reader instead of just showing "Lire", but only if the file turns
    /// out to already be downloaded locally (`BookDownloadViewModel`'s own `.readyToOpen` check);
    /// otherwise this screen is as far as Handoff can take you, same as before.
    private let autoOpenReader: Bool

    init(request: BookRequest, client: APIClient, autoOpenReader: Bool = false) {
        _viewModel = State(initialValue: RequestDetailViewModel(request: request, client: client))
        self.client = client
        self.autoOpenReader = autoOpenReader
    }

    private var request: BookRequest { viewModel.request }

    var body: some View {
        ZStack {
            DashboardBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    header
                    if request.status == .completed && request.hasDownloadableContent {
                        HStack(spacing: 10) {
                            BookDownloadButton(
                                requestId: request.id, suggestedTitle: request.title, format: request.format, thumbnail: request.thumbnail,
                                autoOpenReader: autoOpenReader,
                                onReaderProgressUpdate: { percent in
                                    Task { await commitReadingProgress(percent) }
                                },
                                initialEpubLocation: linkedReadingEntry?.epubLocation,
                                onReaderLocationUpdate: { locatorJSON in
                                    Task { await commitReadingLocation(locatorJSON) }
                                }
                            )
                            .frame(maxWidth: .infinity)
                            Button {
                                isPresentingSendByEmail = true
                            } label: {
                                Text("Envoyer par email").frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                    if request.thumbnail.isEmpty {
                        metadataSuggestionCard
                    }
                    if !infoLinks.isEmpty {
                        infoLinksCard
                    }
                    metadata
                    if !request.userComment.isEmpty {
                        Label(request.userComment, systemImage: "text.bubble")
                            .font(.footnote)
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                }
                .padding(20)
            }
        }
        .navigationTitle(request.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    isPresentingDiscussion = true
                } label: {
                    DiscussionToolbarIcon(unseenCount: request.unseenCommentsCount)
                }
                .tint(AppTheme.brand)
            }
            if request.isEditableByUser {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        isPresentingEdit = true
                    } label: {
                        Label("Modifier", systemImage: "pencil")
                    }
                }
            }
            if request.status == .completed {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        isPresentingFixShelves = true
                    } label: {
                        Label("Corriger les étagères", systemImage: "books.vertical")
                    }
                }
            }
            if request.status == .pending || request.status == .canceled {
                ToolbarItem(placement: .destructiveAction) {
                    Button(role: .destructive) {
                        showDeleteConfirmation = true
                    } label: {
                        Label("Supprimer", systemImage: "trash")
                    }
                    .tint(AppTheme.statusRed)
                }
            }
        }
        .sheet(isPresented: $isPresentingFixShelves) {
            NavigationStack {
                FixShelvesView(requestId: request.id, isAdmin: session.currentUser?.isAdmin ?? false, client: client)
            }
        }
        .sheet(isPresented: $isPresentingSendByEmail) {
            NavigationStack {
                SendByEmailSheet(requestId: request.id, client: client)
            }
        }
        .sheet(isPresented: $isPresentingEdit) {
            NavigationStack {
                EditRequestView(request: request) { updated in
                    viewModel.applyEdit(updated)
                }
            }
        }
        .confirmationDialog("Supprimer cette demande ?", isPresented: $showDeleteConfirmation, titleVisibility: .visible) {
            Button("Supprimer", role: .destructive) {
                Task {
                    if await viewModel.delete() { dismiss() }
                }
            }
        }
        .sheet(isPresented: $isPresentingMetadataPicker) {
            NavigationStack {
                metadataPickerSheet
            }
        }
        .navigationDestination(isPresented: $isPresentingDiscussion) {
            MessageThreadView(
                comments: request.comments,
                draft: Binding(get: { viewModel.commentDraft }, set: { viewModel.commentDraft = $0 }),
                isSending: viewModel.isSending,
                errorMessage: viewModel.errorMessage,
                isMine: { $0.role == .user },
                onSend: { Task { await viewModel.sendComment() } }
            )
        }
        .task { await viewModel.markCommentsSeen() }
        .task {
            // Auto-runs the moment a cover-less request opens — the search itself needs no
            // confirmation (read-only, no state changed). *Applying* a result still always
            // needs an explicit tap: the server used to silently apply the first Google Books
            // match and that produced wrong covers on ambiguous titles (e.g. two books
            // sharing a word), which is exactly why the candidates-preview flow exists at all
            // — auto-applying here would reintroduce that same failure mode.
            if request.thumbnail.isEmpty {
                await viewModel.loadMetadataCandidates()
            }
        }
        .task {
            guard request.status == .completed && request.hasDownloadableContent else { return }
            linkedReadingEntry = try? await ReadingService(client: client).list()
                .first(where: { $0.linkedRequest?.id == request.id })
        }
        .task {
            guard request.sourceConnector == "valentine" else { return }
            let quota = try? await UserService(client: client).valentineQuota()
            hasOwnValentineAccount = quota?.source == "own"
        }
    }

    // MARK: Metadata recovery

    /// Shown when a request has no cover — e.g. created via Valentine/Fourtoutici direct
    /// download or the Siri shortcut, which only ever send title/author, no Google Books
    /// volume. The search runs automatically (see the `.task` above); this only surfaces
    /// the result and always requires an explicit tap to apply one.
    @ViewBuilder
    private var metadataSuggestionCard: some View {
        VStack(alignment: .leading, spacing: 10) {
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
        .frame(maxWidth: .infinity, alignment: .leading)
        .dashboardCard()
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

    private var header: some View {
        HStack(alignment: .top, spacing: 16) {
            AsyncImage(url: request.thumbnail.secureImageURL) { phase in
                if let image = phase.image {
                    image.resizable().aspectRatio(contentMode: .fill)
                } else {
                    Image(systemName: "book.closed.fill").foregroundStyle(AppTheme.textTertiary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(width: 84, height: 116)
            .background(AppTheme.imagePlaceholderFill, in: .rect(cornerRadius: 10))
            .clipShape(.rect(cornerRadius: 10))

            VStack(alignment: .leading, spacing: 8) {
                Text(request.title).font(.title3.weight(.semibold)).foregroundStyle(AppTheme.textPrimary)
                Text(request.author).foregroundStyle(AppTheme.textSecondary)
                RequestStatusPill(status: request.status)
                if !request.adminComment.isEmpty {
                    Label(request.adminComment, systemImage: "person.badge.shield.checkmark")
                        .font(.caption)
                        .foregroundStyle(AppTheme.statusOrange)
                }
            }
        }
    }

    private var infoLinks: [InfoLinksRow.Item] {
        InfoLinksRow.items(for: request, showsSourceLink: request.sourceConnector == "fourtoutici" || hasOwnValentineAccount)
    }

    private var infoLinksCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Liens", systemImage: "link")
            InfoLinksRow(items: infoLinks)
        }
        .dashboardCard(cornerRadius: 16)
    }

    private var metadata: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Détails", systemImage: "info.circle")

            VStack(alignment: .leading, spacing: 6) {
                metadataRow("Format", request.format.displayName)
                metadataRow("Catégorie", request.category.displayName)
                if request.pageCount > 0 {
                    metadataRow("Pages", "\(request.pageCount)")
                }
                metadataRow("Demandé le", request.createdAt.formatted(date: .abbreviated, time: .omitted))
                if !request.description.isEmpty {
                    Divider().overlay(AppTheme.cardBorder).padding(.vertical, 4)
                    ExpandableText(text: request.description)
                }
            }
        }
        .dashboardCard(cornerRadius: 16)
    }

    private func metadataRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).foregroundStyle(AppTheme.textSecondary)
            Spacer()
            Text(value).foregroundStyle(AppTheme.textPrimary)
        }
        .font(.subheadline)
    }

    private func sectionTitle(_ title: String, systemImage: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: systemImage).foregroundStyle(AppTheme.brand)
            Text(title).foregroundStyle(AppTheme.textPrimary)
        }
        .font(.subheadline.weight(.semibold))
    }

    /// Reading from a request's own detail screen (as opposed to its `ReadingEntry` counterpart
    /// in Bibliothèque, which owns the progress binding directly) has no reading-library view
    /// model in scope here — best-effort: look up the entry the server auto-creates for a
    /// completed request and update its `readingProgress` directly, so "Lire" from Demandes keeps
    /// Bibliothèque's progress bar in sync too. Silently no-ops if the lookup fails or finds
    /// nothing (e.g. the entry was since removed from the library) — matches the low-stakes
    /// nature of this app-wide already (see `ReadingLibraryDetailViewModel.commitProgress`).
    /// Mirrors `ReadingLibraryDetailViewModel.commitProgress()` — reaching 100% in the reader
    /// auto-marks the entry as read here too, not just when reading from Bibliothèque directly.
    private func commitReadingProgress(_ percent: Int) async {
        guard let entry = await resolvedLinkedReadingEntry() else { return }
        let shouldMarkRead = percent >= 100 && entry.status != .read
        _ = try? await ReadingService(client: client).update(
            id: entry.id, status: shouldMarkRead ? .read : nil, readingProgress: percent
        )
    }

    private func commitReadingLocation(_ locatorJSON: String) async {
        guard let entry = await resolvedLinkedReadingEntry() else { return }
        _ = try? await ReadingService(client: client).update(id: entry.id, epubLocation: locatorJSON)
    }

    /// `linkedReadingEntry` as prefetched by the `.task` above, with a fallback re-fetch for the
    /// edge case where the request only just completed (and so got its `ReadingList` entry
    /// created) during this screen's lifetime, after that `.task` already ran and found nothing.
    private func resolvedLinkedReadingEntry() async -> ReadingEntry? {
        if let linkedReadingEntry { return linkedReadingEntry }
        guard let entries = try? await ReadingService(client: client).list(),
              let entry = entries.first(where: { $0.linkedRequest?.id == request.id })
        else { return nil }
        linkedReadingEntry = entry
        return entry
    }
}
