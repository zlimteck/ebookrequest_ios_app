import SwiftUI

/// "Prochaines sorties" (issue #52, backend) — a global, user-agnostic list of upcoming releases
/// aggregated from BnF and Hardcover, refreshed once a day server-side. Not tied to followed
/// authors at all (see `AuthorsView` for that, a separate feature) — this is discovery content,
/// same spirit as "Recommandations IA"/"Tendances", so it's reached the same way: a card on Mes
/// demandes, not a dedicated tab (the tab bar is already at its reasonable limit, see
/// `RootView`'s own doc comment on why `.recommendations` isn't a tab either).
struct UpcomingReleasesView: View {
    @Environment(SessionManager.self) private var session
    @State private var viewModel: UpcomingReleasesViewModel?
    @State private var selectedRelease: UpcomingRelease?
    @State private var requestQuery: String?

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
        .navigationTitle("Prochaines sorties")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let viewModel {
                ToolbarItem(placement: .primaryAction) {
                    sourceFilterMenu(viewModel)
                }
                ToolbarItem(placement: .primaryAction) {
                    sortMenu(viewModel)
                }
            }
        }
        .sheet(item: $selectedRelease) { release in
            NavigationStack {
                UpcomingReleaseDetailView(release: release) {
                    requestQuery = release.title
                    selectedRelease = nil
                }
            }
            .presentationDetents([.medium, .large])
        }
        .sheet(item: Binding(
            get: { requestQuery.map(RequestQueryBox.init) },
            set: { requestQuery = $0?.value }
        )) { box in
            NavigationStack {
                NewRequestView(initialQuery: box.value)
            }
        }
        .task {
            if viewModel == nil {
                viewModel = UpcomingReleasesViewModel(client: session.apiClient)
            }
            await viewModel?.loadIfNeeded()
        }
    }

    @ViewBuilder
    private func content(_ viewModel: UpcomingReleasesViewModel) -> some View {
        @Bindable var viewModel = viewModel

        if viewModel.isLoading && viewModel.config == nil {
            ProgressView().tint(AppTheme.brand)
        } else if viewModel.isEnabled == false {
            ContentUnavailableView(
                "Prochaines sorties désactivé",
                systemImage: "calendar.badge.clock",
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

                if viewModel.items.isEmpty && !viewModel.isLoading {
                    ContentUnavailableView(
                        "Aucune sortie à venir",
                        systemImage: "calendar.badge.clock",
                        description: Text(viewModel.searchText.isEmpty ? "Revenez plus tard." : "Aucun résultat pour cette recherche.")
                    )
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                } else {
                    ForEach(viewModel.items) { release in
                        releaseCard(viewModel, release)
                            .listRowSeparator(.hidden)
                            .listRowBackground(Color.clear)
                            .listRowInsets(EdgeInsets(top: 4, leading: 20, bottom: 4, trailing: 20))
                            .task { await viewModel.loadMoreIfNeeded(currentItem: release) }
                    }
                    if viewModel.isLoadingMore {
                        ProgressView().tint(AppTheme.brand).frame(maxWidth: .infinity)
                            .listRowSeparator(.hidden)
                            .listRowBackground(Color.clear)
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .searchable(text: $viewModel.searchText, placement: .navigationBarDrawer(displayMode: .always), prompt: "Titre ou auteur")
            .refreshable { await viewModel.reload() }
        }
    }

    /// Mirrors `RequestListView.statusFilterMenu` — a toolbar `Menu`, not inline chips, matching
    /// how every other filter in this app is presented.
    private func sourceFilterMenu(_ viewModel: UpcomingReleasesViewModel) -> some View {
        @Bindable var viewModel = viewModel
        return Menu {
            Picker("Source", selection: $viewModel.sourceFilter) {
                Text(countLabel("Toutes", viewModel.sourceCounts?.all)).tag(UpcomingReleaseSource?.none)
                ForEach(UpcomingReleaseSource.allCases) { source in
                    Text(countLabel(source.displayName, source == .bnf ? viewModel.sourceCounts?.bnf : viewModel.sourceCounts?.hardcover))
                        .tag(UpcomingReleaseSource?.some(source))
                }
            }
        } label: {
            Label(
                "Source",
                systemImage: viewModel.sourceFilter == nil ? "line.3.horizontal.decrease.circle" : "line.3.horizontal.decrease.circle.fill"
            )
        }
        .onChange(of: viewModel.sourceFilter) { _, _ in viewModel.applyFilters() }
    }

    private func countLabel(_ label: String, _ count: Int?) -> String {
        count.map { "\(label) (\($0))" } ?? label
    }

    private func sortMenu(_ viewModel: UpcomingReleasesViewModel) -> some View {
        @Bindable var viewModel = viewModel
        return Menu {
            Picker("Trier par", selection: $viewModel.sort) {
                ForEach(UpcomingReleasesSort.allCases) { sort in
                    Text(sort.displayName).tag(sort)
                }
            }
            Divider()
            Picker("Ordre", selection: $viewModel.descending) {
                Text("Croissant").tag(false)
                Text("Décroissant").tag(true)
            }
        } label: {
            Label("Trier", systemImage: "arrow.up.arrow.down")
        }
        .onChange(of: viewModel.sort) { _, _ in viewModel.applyFilters() }
        .onChange(of: viewModel.descending) { _, _ in viewModel.applyFilters() }
    }

    /// Tapping the whole card opens a detail sheet first — exactly `RecommendationDetailView`'s
    /// own two-step flow ("Recommandations IA"), not a direct jump into "Nouvelle demande" — the
    /// detail sheet's own "Demander ce livre" button is what actually opens it.
    private func releaseCard(_ viewModel: UpcomingReleasesViewModel, _ release: UpcomingRelease) -> some View {
        let isDuplicate = viewModel.isDuplicate(release)
        return Button {
            selectedRelease = release
        } label: {
            HStack(alignment: .top, spacing: 12) {
                AsyncImage(url: release.coverUrl.isEmpty ? nil : URL(string: release.coverUrl)) { phase in
                    if let image = phase.image {
                        image.resizable().aspectRatio(contentMode: .fill)
                    } else {
                        Image(systemName: "book.closed")
                            .foregroundStyle(AppTheme.textTertiary)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
                .frame(width: 48, height: 68)
                .background(AppTheme.imagePlaceholderFill, in: .rect(cornerRadius: 8))
                .clipShape(.rect(cornerRadius: 8))

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(release.source.displayName)
                            .font(.caption2.weight(.semibold))
                            .lineLimit(1)
                            .fixedSize()
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .foregroundStyle(.white)
                            .background(Capsule().fill(release.source == .bnf ? AppTheme.statusBlue : AppTheme.statusOrange))
                        Text(release.releaseDate.formatted(date: .abbreviated, time: .omitted))
                            .font(.caption2)
                            .foregroundStyle(AppTheme.textTertiary)
                    }
                    Text(release.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                        .lineLimit(2)
                    if !release.author.isEmpty {
                        Text(release.author)
                            .font(.caption)
                            .foregroundStyle(AppTheme.textSecondary)
                            .lineLimit(1)
                    }
                    if !release.publisher.isEmpty {
                        Text(release.publisher)
                            .font(.caption2)
                            .foregroundStyle(AppTheme.textTertiary)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 0)

                if isDuplicate {
                    Text("Déjà demandé")
                        .font(.caption2)
                        .foregroundStyle(AppTheme.textTertiary)
                } else {
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppTheme.textTertiary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isDuplicate)
        .dashboardCard(cornerRadius: 16, padding: 12)
        .opacity(isDuplicate ? 0.5 : 1)
        .task { await viewModel.checkDuplicateIfNeeded(release) }
    }

    private struct RequestQueryBox: Identifiable {
        let value: String
        var id: String { value }
    }
}

/// Mirrors `RecommendationDetailView` (Recommandations IA) exactly — cover/title/source instead
/// of a genre badge, publisher/release date instead of a "why this book" block, same
/// "Demander ce livre" button at the bottom.
private struct UpcomingReleaseDetailView: View {
    let release: UpcomingRelease
    var onRequest: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            DashboardBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(alignment: .top, spacing: 16) {
                        AsyncImage(url: release.coverUrl.isEmpty ? nil : URL(string: release.coverUrl)) { phase in
                            if let image = phase.image {
                                image.resizable().aspectRatio(contentMode: .fill)
                            } else {
                                Image(systemName: "book.closed")
                                    .foregroundStyle(AppTheme.textTertiary)
                                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                            }
                        }
                        .frame(width: 80, height: 112)
                        .background(AppTheme.imagePlaceholderFill, in: .rect(cornerRadius: 10))
                        .clipShape(.rect(cornerRadius: 10))

                        VStack(alignment: .leading, spacing: 6) {
                            Text(release.source.displayName)
                                .font(.caption2.weight(.semibold))
                                .padding(.horizontal, 9)
                                .padding(.vertical, 3)
                                .foregroundStyle(.white)
                                .background(Capsule().fill(release.source == .bnf ? AppTheme.statusBlue : AppTheme.statusOrange))
                            Text(release.title)
                                .font(.title3.weight(.bold))
                                .foregroundStyle(AppTheme.textPrimary)
                            if !release.author.isEmpty {
                                Text(release.author)
                                    .font(.subheadline)
                                    .foregroundStyle(AppTheme.textSecondary)
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Parution")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(AppTheme.textPrimary)
                        Text(release.releaseDate.formatted(date: .long, time: .omitted))
                            .font(.subheadline)
                            .foregroundStyle(AppTheme.textSecondary)
                        if !release.publisher.isEmpty {
                            Text(release.publisher)
                                .font(.footnote)
                                .foregroundStyle(AppTheme.textTertiary)
                        }
                        if !release.genre.isEmpty {
                            Text(release.genre)
                                .font(.footnote)
                                .foregroundStyle(AppTheme.textTertiary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .dashboardCard(cornerRadius: 16, padding: 14)

                    Button {
                        onRequest()
                    } label: {
                        Text("Demander ce livre").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(AppTheme.brand)
                }
                .padding(20)
            }
        }
        .navigationTitle("Prochaine sortie")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Fermer") { dismiss() }
            }
        }
    }
}
