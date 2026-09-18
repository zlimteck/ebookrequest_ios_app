import SwiftUI

struct ReadingEntryDetailView: View {
    @State private var viewModel: ReadingLibraryDetailViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(SessionManager.self) private var session
    @State private var showDeleteConfirmation = false
    @State private var isPresentingMetadataPicker = false
    @State private var isPresentingSendByEmail = false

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
                        BookDownloadButton(requestId: linkedRequest.id, suggestedTitle: entry.title, thumbnail: entry.thumbnail)
                        Button {
                            isPresentingSendByEmail = true
                        } label: {
                            Label("Envoyer par email", systemImage: "envelope").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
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
                if entry.status == .read {
                    RatingPicker(rating: Binding(
                        get: { viewModel.rating },
                        set: { newValue in
                            viewModel.rating = newValue
                            Task { await viewModel.commitRating() }
                        }
                    ), size: .small)
                    .padding(.top, 4)
                }
            }
        }
    }

    private func enrichedMetadata(_ volumeInfo: GoogleBookResult.VolumeInfo) -> some View {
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

            Toggle("Lu", isOn: Binding(
                get: { entry.status == .read },
                set: { isRead in
                    Task { await viewModel.updateStatus(isRead ? .read : .unread) }
                }
            ))
            .tint(AppTheme.brand)

            if entry.status == .unread {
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
            TextEditor(text: $viewModel.notes)
                .frame(minHeight: 100)
                .scrollContentBackground(.hidden)
                .onChange(of: viewModel.notes) { _, _ in
                    viewModel.scheduleNotesCommit()
                }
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
                    .foregroundStyle(.yellow)
                    .onTapGesture {
                        rating = (rating == star) ? 0 : star
                    }
            }
        }
    }
}
