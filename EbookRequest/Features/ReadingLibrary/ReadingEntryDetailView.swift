import SwiftUI

struct ReadingEntryDetailView: View {
    @State private var viewModel: ReadingLibraryDetailViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(SessionManager.self) private var session
    @State private var showDeleteConfirmation = false
    @State private var isPresentingMetadataPicker = false
    @State private var isPresentingSendByEmail = false
    @State private var isPresentingFixShelves = false

    init(entry: ReadingEntry, client: APIClient) {
        _viewModel = State(initialValue: ReadingLibraryDetailViewModel(entry: entry, client: client))
    }

    private var entry: ReadingEntry { viewModel.entry }

    var body: some View {
        ZStack {
            DashboardBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    header
                    if let linkedRequest = entry.linkedRequest, linkedRequest.hasDownloadableContent {
                        HStack(spacing: 10) {
                            BookDownloadButton(
                                requestId: linkedRequest.id, suggestedTitle: entry.title, thumbnail: entry.thumbnail,
                                onReaderProgressUpdate: { percent in
                                    viewModel.readingProgress = percent
                                    Task { await viewModel.commitProgress() }
                                },
                                initialEpubLocation: entry.epubLocation,
                                onReaderLocationUpdate: { locatorJSON in
                                    Task { await viewModel.commitLocation(locatorJSON) }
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
                    if entry.thumbnail.isEmpty {
                        metadataSuggestionCard
                    }
                    if let volumeInfo = viewModel.enrichedVolumeInfo {
                        enrichedMetadata(volumeInfo)
                    }
                    statusCard
                    notesCard
                    if let errorMessage = viewModel.errorMessage {
                        Text(errorMessage).font(.footnote).foregroundStyle(AppTheme.statusRed)
                    }
                    Button("Retirer de la bibliothèque", role: .destructive) {
                        showDeleteConfirmation = true
                    }
                    .frame(maxWidth: .infinity)
                    .buttonStyle(.bordered)
                }
                .padding(20)
            }
        }
        .navigationTitle(entry.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            // Only meaningful for an entry backed by a request — Calibre-Web shelf membership
            // is tracked per request server-side, and a manually-added library entry has none.
            if entry.linkedRequest != nil {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        isPresentingFixShelves = true
                    } label: {
                        Label("Corriger les étagères", systemImage: "books.vertical")
                            .labelStyle(.iconOnly)
                            .font(.system(size: 17, weight: .semibold))
                    }
                }
            }
        }
        .confirmationDialog("Retirer ce livre de votre bibliothèque ?", isPresented: $showDeleteConfirmation, titleVisibility: .visible) {
            Button("Retirer", role: .destructive) {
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
        .sheet(isPresented: $isPresentingSendByEmail) {
            if let linkedRequestId = entry.linkedRequest?.id {
                NavigationStack {
                    SendByEmailSheet(requestId: linkedRequestId, client: session.apiClient)
                }
            }
        }
        .sheet(isPresented: $isPresentingFixShelves, onDismiss: {
            // The sheet may have just changed the push outcome — re-read it so the badge above
            // reflects the fix instead of keeping the stale failure on screen.
            Task { await viewModel.refreshSyncState() }
        }) {
            if let linkedRequestId = entry.linkedRequest?.id {
                NavigationStack {
                    FixShelvesView(requestId: linkedRequestId, isAdmin: session.currentUser?.isAdmin ?? false, client: session.apiClient)
                }
            }
        }
        .task {
            // Same reasoning as `RequestDetailView`: the search runs automatically, but
            // applying a result always needs an explicit tap.
            if entry.thumbnail.isEmpty {
                await viewModel.loadMetadataCandidates()
            }
            await viewModel.loadEnrichedMetadataIfNeeded()
        }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 16) {
            AsyncImage(url: entry.thumbnail.secureImageURL) { phase in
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
                Text(entry.title).font(.title3.weight(.semibold)).foregroundStyle(AppTheme.textPrimary)
                Text(entry.author).foregroundStyle(AppTheme.textSecondary)
                ReadingSyncBadges(
                    entry: entry, showsDetails: true,
                    onFixCalibre: entry.linkedRequest == nil ? nil : { isPresentingFixShelves = true }
                )
            }
        }
    }

    private func enrichedMetadata(_ volumeInfo: GoogleBookResult.VolumeInfo) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Détails", systemImage: "info.circle")

            VStack(alignment: .leading, spacing: 6) {
                if let categories = volumeInfo.categories, let category = categories.first {
                    metadataRow("Catégorie", category)
                }
                if let pageCount = volumeInfo.pageCount, pageCount > 0 {
                    metadataRow("Pages", "\(pageCount)")
                }
                if let publishedDate = volumeInfo.publishedDate, let formatted = formattedPublishedDate(publishedDate) {
                    metadataRow("Publié le", formatted)
                }
                if let description = volumeInfo.description, !description.isEmpty {
                    Divider().overlay(AppTheme.cardBorder).padding(.vertical, 4)
                    ExpandableText(text: description)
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

    /// Google Books' `publishedDate` comes back in varying precision (`"2025"`, `"2025-03"`,
    /// `"2025-03-12"`, or a full ISO instant like `"2025-03-12T00:00:00Z"`) — falls back through
    /// each format rather than showing the raw ISO string.
    private func formattedPublishedDate(_ raw: String) -> String? {
        guard !raw.isEmpty else { return nil }
        let isoFormatter = ISO8601DateFormatter()
        isoFormatter.formatOptions = [.withInternetDateTime]
        if let date = isoFormatter.date(from: raw) ?? ISO8601DateFormatter().date(from: raw) {
            return date.formatted(.dateTime.day().month(.wide).year().locale(Locale(identifier: "fr_FR")))
        }
        let dateOnlyFormatter = DateFormatter()
        dateOnlyFormatter.locale = Locale(identifier: "fr_FR")
        for (inputFormat, outputTemplate) in [("yyyy-MM-dd", "d MMMM yyyy"), ("yyyy-MM", "MMMM yyyy"), ("yyyy", "yyyy")] {
            dateOnlyFormatter.dateFormat = inputFormat
            if let date = dateOnlyFormatter.date(from: raw) {
                dateOnlyFormatter.dateFormat = outputTemplate
                return dateOnlyFormatter.string(from: date)
            }
        }
        return raw
    }

    private var statusCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            sectionTitle("Statut", systemImage: "checkmark.circle")

            // A `Button` that flips its own label, not a `Toggle` — a switch reads as an ongoing
            // setting (like "Notifications activées"), while "j'ai fini ce livre" is a one-shot
            // action with no real symmetric on/off meaning. Matches Apple Livres' own pattern.
            Button {
                Task { await viewModel.updateStatus(entry.status == .read ? .unread : .read) }
            } label: {
                Text(entry.status == .read ? "Marquer comme non lu" : "Marquer comme lu")
            }
            .tint(AppTheme.brand)

            if entry.status == .read {
                Divider().overlay(AppTheme.cardBorder)

                // Rating lives right under the "Marquer comme lu" button rather than up in the
                // header — it used to only appear there once the book was already marked read,
                // disconnected from the action that made it show up, so nothing prompted the
                // user to rate right after finishing. This keeps "je finis → je note" as one
                // visible flow instead of a hidden appearance further up the screen.
                VStack(alignment: .leading, spacing: 8) {
                    if let readAt = entry.readAt {
                        Text("Terminé le \(readAt.formatted(.dateTime.day().month(.wide).year().locale(Locale(identifier: "fr_FR"))))")
                            .font(.footnote)
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                    RatingPicker(rating: Binding(
                        get: { viewModel.rating },
                        set: { newValue in
                            viewModel.rating = newValue
                            Task { await viewModel.commitRating() }
                        }
                    ))
                }
            } else {
                Divider().overlay(AppTheme.cardBorder)

                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Progression").foregroundStyle(AppTheme.textSecondary)
                        Spacer()
                        Text("\(viewModel.readingProgress)%").foregroundStyle(AppTheme.textPrimary)
                    }
                    .font(.subheadline)
                    Slider(
                        value: Binding(
                            get: { Double(viewModel.readingProgress) },
                            set: { viewModel.readingProgress = Int($0) }
                        ),
                        in: 0...100,
                        step: 5,
                        onEditingChanged: { editing in
                            if !editing { Task { await viewModel.commitProgress() } }
                        }
                    )
                    .tint(AppTheme.brand)
                }
            }
        }
        .dashboardCard()
    }

    private var notesCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            sectionTitle("Notes personnelles", systemImage: "note.text")
            ZStack(alignment: .topLeading) {
                // `TextEditor` has no native placeholder parameter — an empty one just looks
                // like a blank box with no hint of what it's for. Overlaying plain `Text`
                // underneath (ignored by taps, since it sits behind the transparent editor) is
                // the standard SwiftUI workaround.
                if viewModel.notes.isEmpty {
                    Text("Ajoute une note personnelle sur ce livre…")
                        .foregroundStyle(AppTheme.textTertiary)
                        .padding(.top, 8)
                        .padding(.leading, 5)
                        .allowsHitTesting(false)
                }
                TextEditor(text: $viewModel.notes)
                    .scrollContentBackground(.hidden)
                    .onChange(of: viewModel.notes) { _, _ in
                        viewModel.scheduleNotesCommit()
                    }
            }
            .frame(minHeight: 100)
        }
        .dashboardCard()
    }

    private func sectionTitle(_ title: String, systemImage: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: systemImage).foregroundStyle(AppTheme.brand)
            Text(title).foregroundStyle(AppTheme.textPrimary)
        }
        .font(.subheadline.weight(.semibold))
    }

    // MARK: Metadata recovery

    @ViewBuilder
    private var metadataSuggestionCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            metadataSuggestionContent
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .dashboardCard()
    }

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
                AsyncImage(url: topCandidate.volumeInfo.imageLinks?.thumbnail?.secureImageURL) { phase in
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
                    Text(topCandidate.volumeInfo.title).font(.subheadline.weight(.medium)).foregroundStyle(AppTheme.textPrimary).lineLimit(2)
                    Text(topCandidate.authorsText).font(.caption).foregroundStyle(AppTheme.textSecondary)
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

    private func metadataCandidateRow(_ candidate: GoogleBookResult) -> some View {
        Button {
            Task {
                if await viewModel.applyMetadataCandidate(candidate) {
                    isPresentingMetadataPicker = false
                }
            }
        } label: {
            HStack(spacing: 12) {
                AsyncImage(url: candidate.volumeInfo.imageLinks?.thumbnail?.secureImageURL) { phase in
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
                    Text(candidate.volumeInfo.title).font(.body.weight(.medium)).foregroundStyle(AppTheme.textPrimary).lineLimit(2)
                    Text(candidate.authorsText).font(.subheadline).foregroundStyle(AppTheme.textSecondary)
                }
            }
        }
        .buttonStyle(.plain)
        .dashboardCard(cornerRadius: 14, padding: 10)
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
    }
}

private struct RatingPicker: View {
    enum Size {
        case small
        case regular

        var font: Font {
            switch self {
            case .small: return .footnote
            case .regular: return .title2
            }
        }
    }

    @Binding var rating: Int
    var size: Size = .regular

    var body: some View {
        HStack(spacing: size == .small ? 3 : 8) {
            ForEach(1...5, id: \.self) { star in
                Image(systemName: star <= rating ? "star.fill" : "star")
                    .font(size.font)
                    .foregroundStyle(.white)
                    .onTapGesture {
                        rating = (rating == star) ? 0 : star
                    }
                    // Individual stars stay tappable for sighted users (unchanged), but VoiceOver
                    // sees 5 separate decorative images with no trait — there was no way at all to
                    // set a rating with VoiceOver. `.accessibilityHidden` removes each star from
                    // the accessibility tree; the group below exposes the whole thing as one
                    // adjustable element instead (swipe up/down), same pattern as a native Stepper.
                    .accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Note")
        .accessibilityValue(rating == 0 ? "Aucune note" : "\(rating) étoile\(rating > 1 ? "s" : "") sur 5")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: rating = min(rating + 1, 5)
            case .decrement: rating = max(rating - 1, 0)
            @unknown default: break
            }
        }
    }
}
