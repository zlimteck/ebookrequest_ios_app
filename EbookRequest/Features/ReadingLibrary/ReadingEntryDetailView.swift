import SwiftUI

struct ReadingEntryDetailView: View {
    @State private var viewModel: ReadingLibraryDetailViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var showDeleteConfirmation = false
    @State private var isPresentingMetadataPicker = false

    init(entry: ReadingEntry, client: APIClient) {
        _viewModel = State(initialValue: ReadingLibraryDetailViewModel(entry: entry, client: client))
    }

    private var entry: ReadingEntry { viewModel.entry }

    var body: some View {
        ZStack {
            DashboardBackground()

            Form {
                Section {
                    HStack(alignment: .top, spacing: 16) {
                        AsyncImage(url: entry.thumbnail.secureImageURL) { phase in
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
                            Text(entry.title).font(.headline).foregroundStyle(AppTheme.textPrimary)
                            Text(entry.author).foregroundStyle(AppTheme.textSecondary)
                        }
                    }

                    if let linkedRequest = entry.linkedRequest, linkedRequest.hasDownloadableContent {
                        BookDownloadButton(requestId: linkedRequest.id, suggestedTitle: entry.title)
                            .padding(.top, 4)
                    }
                }
                .listRowBackground(AppTheme.cardFill)

                if entry.thumbnail.isEmpty {
                    Section {
                        metadataSuggestionContent
                    }
                    .listRowBackground(AppTheme.cardFill)
                }

                Section("Statut") {
                    Toggle("Lu", isOn: Binding(
                        get: { entry.status == .read },
                        set: { isRead in
                            Task { await viewModel.updateStatus(isRead ? .read : .unread) }
                        }
                    ))
                    .tint(AppTheme.brand)

                    if entry.status == .unread {
                        VStack(alignment: .leading) {
                            HStack {
                                Text("Progression")
                                Spacer()
                                Text("\(viewModel.readingProgress)%").foregroundStyle(AppTheme.textSecondary)
                            }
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
                .listRowBackground(AppTheme.cardFill)

                if entry.status == .read {
                    Section("Note") {
                        HStack {
                            Spacer()
                            RatingPicker(rating: Binding(
                                get: { viewModel.rating },
                                set: { newValue in
                                    viewModel.rating = newValue
                                    Task { await viewModel.commitRating() }
                                }
                            ))
                            Spacer()
                        }
                    }
                    .listRowBackground(AppTheme.cardFill)
                }

                Section("Notes personnelles") {
                    TextEditor(text: $viewModel.notes)
                        .frame(minHeight: 100)
                        .scrollContentBackground(.hidden)
                        .onChange(of: viewModel.notes) { _, _ in
                            viewModel.scheduleNotesCommit()
                        }
                }
                .listRowBackground(AppTheme.cardFill)

                if let errorMessage = viewModel.errorMessage {
                    Section {
                        Text(errorMessage).foregroundStyle(AppTheme.statusRed)
                    }
                    .listRowBackground(AppTheme.cardFill)
                }

                Section {
                    Button("Retirer de la bibliothèque", role: .destructive) {
                        showDeleteConfirmation = true
                    }
                }
                .listRowBackground(AppTheme.cardFill)
            }
            .scrollContentBackground(.hidden)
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
        .task {
            // Same reasoning as `RequestDetailView`: the search runs automatically, but
            // applying a result always needs an explicit tap.
            if entry.thumbnail.isEmpty {
                await viewModel.loadMetadataCandidates()
            }
        }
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
    @Binding var rating: Int

    var body: some View {
        HStack(spacing: 8) {
            ForEach(1...5, id: \.self) { star in
                Image(systemName: star <= rating ? "star.fill" : "star")
                    .font(.title2)
                    .foregroundStyle(.yellow)
                    .onTapGesture {
                        rating = (rating == star) ? 0 : star
                    }
            }
        }
    }
}
