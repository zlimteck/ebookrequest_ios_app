import SwiftUI
import UIKit

/// Author photo with an initials fallback (e.g. "Jack Ryan" → "JR") instead of a blank circle
/// when `photoUrl` is nil/fails to load — matches the web app's own fallback, which isn't just
/// an empty circle either. Shared by every avatar spot in this file (followed-author row,
/// suggestion card/detail, search-result row) rather than duplicating the same `AsyncImage` four
/// times with slightly different sizes.
///
/// Plain `AsyncImage` isn't enough on its own: Open Library's cover endpoint
/// (`covers.openlibrary.org/a/olid/<key>-M.jpg`) answers HTTP 200 with a tiny blank/grey
/// placeholder image — not a 404 — for an author who genuinely has no photo, so `AsyncImage`'s
/// `.empty`/`.failure` phases never fire and it was rendering that blank placeholder instead of
/// falling through to the initials. Fetches the bytes manually instead and treats anything under
/// `placeholderByteThreshold` as "no real photo" — Open Library's blank placeholder is a few
/// hundred bytes regardless of requested size, while even a small real compressed photo is
/// reliably several KB, so this threshold has wide margin on both sides.
private struct AuthorAvatar: View {
    let photoUrl: String?
    let name: String
    var size: CGFloat = 44

    /// Comfortably above Open Library's actual blank-placeholder size and comfortably below any
    /// real photo, however small/compressed.
    private static let placeholderByteThreshold = 2000

    @State private var loadedImage: UIImage?

    private var initials: String {
        let words = name.split(separator: " ").filter { !$0.isEmpty }
        switch words.count {
        case 0: return "?"
        case 1: return String(words[0].prefix(2)).uppercased()
        default: return "\(words[0].prefix(1))\(words[words.count - 1].prefix(1))".uppercased()
        }
    }

    var body: some View {
        Group {
            if let loadedImage {
                Image(uiImage: loadedImage).resizable().aspectRatio(contentMode: .fill)
            } else {
                Text(initials)
                    .font(.system(size: size * 0.4, weight: .semibold))
                    .foregroundStyle(AppTheme.brand)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(width: size, height: size)
        .background(AppTheme.imagePlaceholderFill, in: .circle)
        .clipShape(.circle)
        .task(id: photoUrl) {
            loadedImage = nil
            guard let photoUrl, let url = URL(string: photoUrl) else { return }
            if let cached = await MetadataSearchCache.authorPhoto.value(for: photoUrl) {
                if !Task.isCancelled, cached.count > Self.placeholderByteThreshold, let image = UIImage(data: cached) {
                    loadedImage = image
                }
                return
            }
            guard let (data, _) = try? await URLSession.shared.data(from: url) else { return }
            await MetadataSearchCache.authorPhoto.store(data, for: photoUrl)
            guard !Task.isCancelled, data.count > Self.placeholderByteThreshold, let image = UIImage(data: data) else { return }
            loadedImage = image
        }
    }
}

/// "Auteurs suivis" (issue #48, backend) — follow an author to get notified (push/email, handled
/// server-side by `authorReleaseCron.js`) of new releases, with an optional auto-request per
/// author. Entirely hidden behind `AuthorFollowConfig.enabled`, an admin-controlled instance-wide
/// toggle (not a per-user setting).
struct AuthorsView: View {
    @Environment(SessionManager.self) private var session
    @State private var viewModel: AuthorsViewModel?
    @State private var isPresentingSearch = false
    @State private var requestAuthorName: String?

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
        .navigationTitle("Auteurs suivis")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if viewModel?.isEnabled != false {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        isPresentingSearch = true
                    } label: {
                        Label("Suivre un auteur", systemImage: "plus")
                    }
                }
            }
        }
        .sheet(isPresented: $isPresentingSearch) {
            if let viewModel {
                NavigationStack {
                    AuthorSearchSheet(viewModel: viewModel)
                }
            }
        }
        .sheet(item: Binding(
            get: { requestAuthorName.map(RequestAuthorBox.init) },
            set: { requestAuthorName = $0?.value }
        )) { box in
            NavigationStack {
                NewRequestView(initialQuery: box.value, initialGoogleMode: .author)
            }
        }
        .task {
            if viewModel == nil {
                viewModel = AuthorsViewModel(client: session.apiClient)
            }
            await viewModel?.loadIfNeeded()
        }
    }

    @ViewBuilder
    private func content(_ viewModel: AuthorsViewModel) -> some View {
        if viewModel.isLoading && viewModel.config == nil {
            ProgressView().tint(AppTheme.brand)
        } else if viewModel.isEnabled == false {
            ContentUnavailableView(
                "Suivi d'auteurs désactivé",
                systemImage: "person.crop.circle.badge.xmark",
                description: Text("Cette fonctionnalité n'est pas activée sur votre serveur.")
            )
        } else {
            List {
                if let errorMessage = viewModel.errorMessage {
                    Text(errorMessage)
                        .font(.caption)
                        .foregroundStyle(AppTheme.statusRed)
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                }

                recommendationsLink(viewModel)
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 4, leading: 20, bottom: 4, trailing: 20))

                if !viewModel.recentReleases.isEmpty {
                    Section {
                        ForEach(viewModel.recentReleases) { release in
                            releaseRow(release)
                                .dashboardCard(cornerRadius: 16, padding: 12)
                                .listRowSeparator(.hidden)
                                .listRowBackground(Color.clear)
                                .listRowInsets(EdgeInsets(top: 4, leading: 20, bottom: 4, trailing: 20))
                        }
                    } header: {
                        Text("Dernières sorties détectées")
                    }
                }

                Section {
                    if viewModel.followed.isEmpty {
                        Text("Vous ne suivez encore aucun auteur. Utilisez le bouton « + » pour en chercher un.")
                            .font(.footnote)
                            .foregroundStyle(AppTheme.textSecondary)
                            .listRowSeparator(.hidden)
                            .listRowBackground(Color.clear)
                    }
                    ForEach(viewModel.followed) { author in
                        followedRow(viewModel, author)
                            .dashboardCard(cornerRadius: 16, padding: 12)
                            .listRowSeparator(.hidden)
                            .listRowBackground(Color.clear)
                            .listRowInsets(EdgeInsets(top: 4, leading: 20, bottom: 4, trailing: 20))
                            .swipeActions(edge: .trailing) {
                                Button(role: .destructive) {
                                    Task { await viewModel.unfollow(author) }
                                } label: {
                                    Label("Ne plus suivre", systemImage: "person.fill.xmark")
                                }
                            }
                    }
                } header: {
                    Text("Suivis")
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .refreshable { await viewModel.load() }
        }
    }

    // MARK: Rows

    private func followedRow(_ viewModel: AuthorsViewModel, _ author: FollowedAuthor) -> some View {
        @Bindable var viewModel = viewModel
        let isPending = viewModel.pendingKeys.contains(author.openLibraryKey)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                AuthorAvatar(photoUrl: author.photoUrl, name: author.name)
                VStack(alignment: .leading, spacing: 2) {
                    Text(author.name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                    Button("Demander un livre") {
                        requestAuthorName = author.name
                    }
                    .font(.caption)
                    .buttonStyle(.plain)
                    .foregroundStyle(AppTheme.brand)
                }
                Spacer()
                if isPending {
                    ProgressView().tint(AppTheme.brand)
                }
            }
            Toggle(
                "Demande automatique à chaque nouveauté",
                isOn: Binding(
                    get: { author.autoRequest },
                    set: { newValue in Task { await viewModel.setAutoRequest(newValue, for: author) } }
                )
            )
            .font(.caption)
            .tint(AppTheme.brand)
        }
        .padding(.vertical, 4)
        .disabled(isPending)
    }

    /// Mirrors `RequestListView.recommendationsLink` exactly — a single card opening a dedicated
    /// full-screen suggestions page, rather than the suggestions inlined directly into this
    /// screen's own list (which is what "Recommandations IA" on Mes demandes does for book
    /// recommendations too).
    private func recommendationsLink(_ viewModel: AuthorsViewModel) -> some View {
        NavigationLink {
            AuthorSuggestionsView(viewModel: viewModel)
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "sparkles")
                    .foregroundStyle(AppTheme.brand)
                Text("Recommandations IA")
                    .foregroundStyle(AppTheme.textPrimary)
                Spacer()
            }
            .font(.subheadline.weight(.medium))
        }
        .buttonStyle(.plain)
        .dashboardCard(cornerRadius: 20)
    }

    private func releaseRow(_ release: AuthorReleaseNotification) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(release.title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppTheme.textPrimary)
            Text(release.author)
                .font(.caption)
                .foregroundStyle(AppTheme.textSecondary)
            if let message = release.message, !message.isEmpty {
                Text(message)
                    .font(.caption2)
                    .foregroundStyle(AppTheme.textTertiary)
            }
        }
        .padding(.vertical, 2)
    }

    private struct RequestAuthorBox: Identifiable {
        let value: String
        var id: String { value }
    }
}

/// Search-and-follow sheet, presented from `AuthorsView`'s "+" toolbar button.
private struct AuthorSearchSheet: View {
    @Bindable var viewModel: AuthorsViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            DashboardBackground()

            List {
                if viewModel.isSearching {
                    ProgressView().tint(AppTheme.brand).frame(maxWidth: .infinity)
                        .listRowBackground(Color.clear)
                } else if viewModel.searchResults.isEmpty && viewModel.searchQuery.count >= 2 {
                    Text("Aucun auteur trouvé.")
                        .font(.footnote)
                        .foregroundStyle(AppTheme.textSecondary)
                        .listRowBackground(Color.clear)
                }
                ForEach(viewModel.searchResults) { result in
                    searchResultRow(result)
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
        }
        .searchable(text: $viewModel.searchQuery, prompt: "Nom d'un auteur")
        .onChange(of: viewModel.searchQuery) { _, _ in viewModel.scheduleSearch() }
        .navigationTitle("Suivre un auteur")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Fermer") { dismiss() }
            }
        }
    }

    private func searchResultRow(_ result: AuthorSearchResult) -> some View {
        let isFollowed = viewModel.followedKeys.contains(result.openLibraryKey)
        let isPending = viewModel.pendingKeys.contains(result.openLibraryKey)
        return HStack(spacing: 12) {
            AuthorAvatar(photoUrl: result.photoUrl, name: result.name)

            VStack(alignment: .leading, spacing: 2) {
                Text(result.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                if !result.topWork.isEmpty {
                    Text("\(result.topWork) · \(result.workCount) œuvre(s)")
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                        .lineLimit(1)
                }
            }
            Spacer()
            if isFollowed {
                Label("Suivi", systemImage: "checkmark.circle.fill")
                    .font(.caption)
                    .labelStyle(.iconOnly)
                    .foregroundStyle(AppTheme.statusGreen)
            } else if isPending {
                ProgressView().tint(AppTheme.brand)
            } else {
                Button("Suivre") {
                    Task { await viewModel.follow(result.openLibraryKey) }
                }
                .buttonStyle(.bordered)
                .tint(AppTheme.brand)
            }
        }
        .listRowBackground(AppTheme.cardFill)
    }
}

/// Mirrors `RecommendationsView` exactly — reached via `AuthorsView.recommendationsLink`, the
/// same "Recommandations IA" card/entry point pattern Mes demandes uses for book recommendations.
private struct AuthorSuggestionsView: View {
    @Bindable var viewModel: AuthorsViewModel
    @State private var selectedSuggestion: AuthorSuggestion?

    var body: some View {
        ZStack {
            DashboardBackground()

            content
        }
        .navigationTitle("Recommandations IA")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    Task { await viewModel.regenerateSuggestions() }
                } label: {
                    if viewModel.isRegenerating {
                        ProgressView().tint(AppTheme.brand)
                    } else {
                        Label("Régénérer", systemImage: "arrow.clockwise")
                    }
                }
                .disabled(!viewModel.canRegenerate)
            }
        }
        .sheet(item: $selectedSuggestion) { suggestion in
            NavigationStack {
                AuthorSuggestionDetailView(viewModel: viewModel, suggestion: suggestion) {
                    selectedSuggestion = nil
                }
            }
            .presentationDetents([.medium, .large])
        }
    }

    @ViewBuilder
    private var content: some View {
        if viewModel.suggestions.isEmpty {
            ContentUnavailableView(
                "Aucune suggestion",
                systemImage: "sparkles",
                description: Text("Suivez quelques auteurs pour obtenir des suggestions personnalisées.")
            )
        } else {
            List {
                ForEach(viewModel.suggestions) { suggestion in
                    Button {
                        selectedSuggestion = suggestion
                    } label: {
                        SuggestionCard(suggestion: suggestion)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .dashboardCard(cornerRadius: 16, padding: 12)
                            .contentShape(.rect(cornerRadius: 16))
                    }
                    .buttonStyle(.plain)
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 4, leading: 20, bottom: 4, trailing: 20))
                }

                Section {
                    HStack {
                        Image(systemName: "arrow.clockwise")
                            .font(.caption2)
                            .foregroundStyle(AppTheme.textTertiary)
                        Text("\(viewModel.regenerationsRemaining)/\(viewModel.regenerationsMax) régénérations restantes cette semaine")
                            .font(.caption2)
                            .foregroundStyle(AppTheme.textTertiary)
                    }
                    .dashboardCard(cornerRadius: 14, padding: 12)
                }
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 4, leading: 20, bottom: 4, trailing: 20))
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
        }
    }
}

/// Mirrors `RecommendationRow` (Recommandations IA) — a tappable card rather than an inline row
/// with its own "Suivre" button, so an author suggestion opens into a detail page the same way a
/// book recommendation does, per the user's own comparison between the two screens.
private struct SuggestionCard: View {
    let suggestion: AuthorSuggestion

    var body: some View {
        HStack(spacing: 12) {
            AuthorAvatar(photoUrl: suggestion.photoUrl, name: suggestion.name, size: 48)

            VStack(alignment: .leading, spacing: 6) {
                Text(suggestion.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .lineLimit(1)
                if let reason = suggestion.reason {
                    Text(reason)
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                        .lineLimit(1)
                }
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(AppTheme.textTertiary)
        }
    }
}

/// Mirrors `RecommendationDetailView` — bio/photo instead of a description, "Suivre cet auteur"
/// instead of "Demander ce livre".
private struct AuthorSuggestionDetailView: View {
    @Bindable var viewModel: AuthorsViewModel
    let suggestion: AuthorSuggestion
    var onFollowed: () -> Void
    @Environment(\.dismiss) private var dismiss

    private var isPending: Bool { viewModel.pendingKeys.contains(suggestion.openLibraryKey) }

    var body: some View {
        ZStack {
            DashboardBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(alignment: .top, spacing: 16) {
                        AuthorAvatar(photoUrl: suggestion.photoUrl, name: suggestion.name, size: 80)

                        VStack(alignment: .leading, spacing: 6) {
                            Text(suggestion.name)
                                .font(.title3.weight(.bold))
                                .foregroundStyle(AppTheme.textPrimary)
                            if let topWork = suggestion.topWork, !topWork.isEmpty {
                                Text(topWork)
                                    .font(.subheadline)
                                    .foregroundStyle(AppTheme.textSecondary)
                            }
                            if let workCount = suggestion.workCount {
                                Text("\(workCount) œuvre(s) répertoriée(s)")
                                    .font(.caption)
                                    .foregroundStyle(AppTheme.textTertiary)
                            }
                        }
                    }

                    if let reason = suggestion.reason {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Pourquoi cette suggestion ?")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(AppTheme.textPrimary)
                            Text(reason)
                                .font(.subheadline)
                                .foregroundStyle(AppTheme.textSecondary)
                        }
                        .dashboardCard(cornerRadius: 16, padding: 14)
                    }

                    Button {
                        Task {
                            await viewModel.follow(suggestion.openLibraryKey)
                            onFollowed()
                        }
                    } label: {
                        if isPending {
                            ProgressView().tint(.white).frame(maxWidth: .infinity)
                        } else {
                            Text("Suivre cet auteur").frame(maxWidth: .infinity)
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(AppTheme.brand)
                    .disabled(isPending)
                }
                .padding(20)
            }
        }
        .navigationTitle("Suggestion")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Fermer") { dismiss() }
            }
        }
    }
}
